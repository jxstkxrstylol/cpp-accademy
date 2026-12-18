// SPDX-License-Identifier: AGPL-3.0-only
#include "ProgressBackend.h"

#include <QDate>
#include <QDateTime>
#include <QDebug>
#include <QDesktopServices>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonParseError>
#include <QSaveFile>
#include <QSet>
#include <QSqlError>
#include <QSqlQuery>
#include <QStandardPaths>

namespace {
QString isoNow()
{
    return QDateTime::currentDateTimeUtc().toString(Qt::ISODate);
}

QString isoToday()
{
    return QDate::currentDate().toString(Qt::ISODate);
}
} // namespace

ProgressBackend::ProgressBackend(QObject *parent)
    : QObject(parent)
    , m_connectionName(QStringLiteral("cpp-academy-%1").arg(reinterpret_cast<quintptr>(this), 0, 16))
{
}

ProgressBackend::~ProgressBackend()
{
    close();
}

void ProgressBackend::close()
{
    if (m_db.isValid()) {
        if (m_db.isOpen())
            m_db.close();
        m_db = QSqlDatabase();
        QSqlDatabase::removeDatabase(m_connectionName);
    }
    m_ready = false;
}

bool ProgressBackend::open(const QString &path)
{
    close();
    m_lastError.clear();

    QString target = path;
    if (target.isEmpty()) {
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
            + QStringLiteral("/cpp-academy");
        if (!QDir().mkpath(dir)) {
            m_lastError = QStringLiteral("Cannot create data directory: %1").arg(dir);
            emit readyChanged();
            return false;
        }
        target = dir + QStringLiteral("/academy.db");
    } else {
        QDir().mkpath(QFileInfo(target).absolutePath());
    }

    m_databasePath = target;
    m_db = QSqlDatabase::addDatabase(QStringLiteral("QSQLITE"), m_connectionName);
    m_db.setDatabaseName(target);
    if (!m_db.open()) {
        m_lastError = m_db.lastError().text();
        m_ready = false;
        emit readyChanged();
        return false;
    }

    QSqlQuery pragma(m_db);
    pragma.exec(QStringLiteral("PRAGMA journal_mode=WAL"));
    pragma.exec(QStringLiteral("PRAGMA foreign_keys=ON"));
    pragma.exec(QStringLiteral("PRAGMA busy_timeout=3000"));

    if (!createSchema()) {
        m_ready = false;
        emit readyChanged();
        return false;
    }

    m_ready = true;
    refreshStats();
    refreshSnippets();
    emit readyChanged();
    return true;
}

bool ProgressBackend::createSchema()
{
    const QStringList statements = {
        QStringLiteral("CREATE TABLE IF NOT EXISTS lessons ("
                       "id TEXT PRIMARY KEY, completed_at TEXT NOT NULL)"),
        QStringLiteral("CREATE TABLE IF NOT EXISTS exercises ("
                       "id TEXT PRIMARY KEY, attempts INTEGER NOT NULL DEFAULT 0, "
                       "mistakes INTEGER NOT NULL DEFAULT 0, completed_at TEXT, last_attempt_at TEXT)"),
        QStringLiteral("CREATE TABLE IF NOT EXISTS projects ("
                       "id TEXT PRIMARY KEY, completed_at TEXT NOT NULL)"),
        QStringLiteral("CREATE TABLE IF NOT EXISTS checks ("
                       "lesson_id TEXT NOT NULL, check_index INTEGER NOT NULL, correct INTEGER NOT NULL, "
                       "answered_at TEXT NOT NULL, PRIMARY KEY(lesson_id, check_index))"),
        QStringLiteral("CREATE TABLE IF NOT EXISTS activity ("
                       "id INTEGER PRIMARY KEY AUTOINCREMENT, day TEXT NOT NULL, ts TEXT NOT NULL, "
                       "kind TEXT NOT NULL, ref TEXT, detail TEXT)"),
        QStringLiteral("CREATE INDEX IF NOT EXISTS idx_activity_day ON activity(day)"),
        QStringLiteral("CREATE TABLE IF NOT EXISTS snippets ("
                       "id INTEGER PRIMARY KEY AUTOINCREMENT, title TEXT NOT NULL, code TEXT NOT NULL, "
                       "created_at TEXT NOT NULL, updated_at TEXT NOT NULL)")
    };

    for (const QString &sql : statements) {
        QSqlQuery query(m_db);
        if (!query.exec(sql)) {
            m_lastError = query.lastError().text();
            qWarning() << "[db] schema error:" << m_lastError;
            return false;
        }
    }
    return true;
}

QString ProgressBackend::nowIso() const
{
    return isoNow();
}

QString ProgressBackend::todayIso() const
{
    return isoToday();
}

bool ProgressBackend::logActivityIfNew(const QString &kind, const QString &ref, const QString &detail)
{
    QSqlQuery existing(m_db);
    existing.prepare(QStringLiteral(
        "SELECT 1 FROM activity WHERE kind = ? AND ref = ? AND day = ? LIMIT 1"));
    existing.addBindValue(kind);
    existing.addBindValue(ref);
    existing.addBindValue(todayIso());
    if (existing.exec() && existing.next())
        return false;
    logActivity(kind, ref, detail);
    return true;
}

void ProgressBackend::logActivity(const QString &kind, const QString &ref, const QString &detail)
{
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral(
        "INSERT INTO activity(day, ts, kind, ref, detail) VALUES(?, ?, ?, ?, ?)"));
    query.addBindValue(todayIso());
    query.addBindValue(nowIso());
    query.addBindValue(kind);
    query.addBindValue(ref);
    query.addBindValue(detail);
    if (!query.exec())
        qWarning() << "[db] activity insert failed:" << query.lastError().text();
}

void ProgressBackend::refreshStats()
{
    m_completedLessonIds.clear();
    m_completedProjectIds.clear();
    m_recentActivity.clear();
    if (!m_db.isOpen())
        return;

    {
        QSqlQuery query(m_db);
        if (query.exec(QStringLiteral("SELECT id FROM lessons ORDER BY completed_at DESC"))) {
            while (query.next())
                m_completedLessonIds.append(query.value(0).toString());
        }
    }
    m_lessonsCompleted = static_cast<int>(m_completedLessonIds.size());

    {
        QSqlQuery query(m_db);
        if (query.exec(QStringLiteral("SELECT id FROM projects ORDER BY completed_at DESC"))) {
            while (query.next())
                m_completedProjectIds.append(query.value(0).toString());
        }
    }
    m_projectsCompleted = static_cast<int>(m_completedProjectIds.size());

    {
        QSqlQuery query(m_db);
        if (query.exec(QStringLiteral(
                "SELECT COUNT(*), COALESCE(SUM(mistakes), 0), "
                "SUM(CASE WHEN completed_at IS NOT NULL THEN 1 ELSE 0 END), "
                "COALESCE(SUM(attempts), 0) FROM exercises"))) {
            if (query.next()) {
                m_totalAttempts = query.value(3).toInt();
                m_totalMistakes = query.value(1).toInt();
                m_exercisesCompleted = query.value(2).toInt();
            }
        }
    }

    {
        QSqlQuery query(m_db);
        if (query.exec(QStringLiteral(
                "SELECT day, ts, kind, ref, detail FROM activity ORDER BY id DESC LIMIT 12"))) {
            while (query.next()) {
                QVariantMap item;
                item[QStringLiteral("day")] = query.value(0).toString();
                item[QStringLiteral("ts")] = query.value(1).toString();
                item[QStringLiteral("kind")] = query.value(2).toString();
                item[QStringLiteral("ref")] = query.value(3).toString();
                item[QStringLiteral("detail")] = query.value(4).toString();
                m_recentActivity.append(item);
            }
        }
    }

    QSet<QDate> activeDays;
    {
        QSqlQuery query(m_db);
        if (query.exec(QStringLiteral("SELECT DISTINCT day FROM activity"))) {
            while (query.next()) {
                const QDate day = QDate::fromString(query.value(0).toString(), Qt::ISODate);
                if (day.isValid())
                    activeDays.insert(day);
            }
        }
    }

    QDate cursor = QDate::currentDate();
    if (!activeDays.contains(cursor))
        cursor = cursor.addDays(-1);
    m_streakDays = 0;
    while (activeDays.contains(cursor)) {
        ++m_streakDays;
        cursor = cursor.addDays(-1);
    }

    emit statsChanged();
}

void ProgressBackend::refreshSnippets()
{
    m_snippets.clear();
    if (!m_db.isOpen())
        return;
    QSqlQuery query(m_db);
    if (query.exec(QStringLiteral(
            "SELECT id, title, code, created_at, updated_at FROM snippets ORDER BY updated_at DESC, id DESC"))) {
        while (query.next()) {
            QVariantMap item;
            item[QStringLiteral("id")] = query.value(0).toInt();
            item[QStringLiteral("title")] = query.value(1).toString();
            item[QStringLiteral("code")] = query.value(2).toString();
            item[QStringLiteral("createdAt")] = query.value(3).toString();
            item[QStringLiteral("updatedAt")] = query.value(4).toString();
            m_snippets.append(item);
        }
    }
    emit snippetsChanged();
}

bool ProgressBackend::isLessonComplete(const QString &id) const
{
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("SELECT 1 FROM lessons WHERE id = ?"));
    query.addBindValue(id);
    return query.exec() && query.next();
}

void ProgressBackend::setLessonComplete(const QString &id, bool complete)
{
    if (!m_ready || id.isEmpty())
        return;
    if (complete) {
        QSqlQuery query(m_db);
        query.prepare(QStringLiteral("INSERT OR IGNORE INTO lessons(id, completed_at) VALUES(?, ?)"));
        query.addBindValue(id);
        query.addBindValue(nowIso());
        if (!query.exec()) {
            qWarning() << "[db] setLessonComplete failed:" << query.lastError().text();
            return;
        }
        if (query.numRowsAffected() > 0)
            logActivity(QStringLiteral("lesson"), id, QStringLiteral("Completed a lesson"));
    } else {
        QSqlQuery query(m_db);
        query.prepare(QStringLiteral("DELETE FROM lessons WHERE id = ?"));
        query.addBindValue(id);
        query.exec();
    }
    refreshStats();
}

bool ProgressBackend::isProjectComplete(const QString &id) const
{
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("SELECT 1 FROM projects WHERE id = ?"));
    query.addBindValue(id);
    return query.exec() && query.next();
}

void ProgressBackend::setProjectComplete(const QString &id, bool complete)
{
    if (!m_ready || id.isEmpty())
        return;
    if (complete) {
        QSqlQuery query(m_db);
        query.prepare(QStringLiteral("INSERT OR IGNORE INTO projects(id, completed_at) VALUES(?, ?)"));
        query.addBindValue(id);
        query.addBindValue(nowIso());
        if (!query.exec()) {
            qWarning() << "[db] setProjectComplete failed:" << query.lastError().text();
            return;
        }
        if (query.numRowsAffected() > 0)
            logActivity(QStringLiteral("project"), id, QStringLiteral("Completed a project"));
    } else {
        QSqlQuery query(m_db);
        query.prepare(QStringLiteral("DELETE FROM projects WHERE id = ?"));
        query.addBindValue(id);
        query.exec();
    }
    refreshStats();
}

void ProgressBackend::recordExercise(const QString &id, bool success, bool mistake)
{
    if (!m_ready || id.isEmpty())
        return;

    bool wasCompleted = false;
    bool existed = false;
    {
        QSqlQuery query(m_db);
        query.prepare(QStringLiteral("SELECT completed_at FROM exercises WHERE id = ?"));
        query.addBindValue(id);
        if (query.exec() && query.next()) {
            existed = true;
            wasCompleted = !query.value(0).isNull() && !query.value(0).toString().isEmpty();
        }
    }

    const QString now = nowIso();
    QSqlQuery query(m_db);
    if (!existed) {
        query.prepare(QStringLiteral(
            "INSERT INTO exercises(id, attempts, mistakes, completed_at, last_attempt_at) "
            "VALUES(?, 1, ?, ?, ?)"));
        query.addBindValue(id);
        query.addBindValue(mistake ? 1 : 0);
        query.addBindValue(success ? QVariant(now) : QVariant(QMetaType(QMetaType::QString)));
        query.addBindValue(now);
    } else {
        query.prepare(QStringLiteral(
            "UPDATE exercises SET attempts = attempts + 1, mistakes = mistakes + ?, "
            "completed_at = CASE WHEN completed_at IS NULL AND ? = 1 THEN ? ELSE completed_at END, "
            "last_attempt_at = ? WHERE id = ?"));
        query.addBindValue(mistake ? 1 : 0);
        query.addBindValue(success ? 1 : 0);
        query.addBindValue(now);
        query.addBindValue(now);
        query.addBindValue(id);
    }
    if (!query.exec()) {
        qWarning() << "[db] recordExercise failed:" << query.lastError().text();
        return;
    }

    if (success && !wasCompleted)
        logActivity(QStringLiteral("exercise"), id, QStringLiteral("Solved an exercise"));
    refreshStats();
}

QVariantMap ProgressBackend::exerciseStats(const QString &id) const
{
    QVariantMap result;
    result[QStringLiteral("attempts")] = 0;
    result[QStringLiteral("mistakes")] = 0;
    result[QStringLiteral("completed")] = false;
    result[QStringLiteral("accuracy")] = 0.0;
    result[QStringLiteral("lastAttemptAt")] = QString();
    if (!m_ready)
        return result;

    QSqlQuery query(m_db);
    query.prepare(QStringLiteral(
        "SELECT attempts, mistakes, completed_at, last_attempt_at FROM exercises WHERE id = ?"));
    query.addBindValue(id);
    if (query.exec() && query.next()) {
        const int attempts = query.value(0).toInt();
        const int mistakes = query.value(1).toInt();
        result[QStringLiteral("attempts")] = attempts;
        result[QStringLiteral("mistakes")] = mistakes;
        result[QStringLiteral("completed")] = !query.value(2).isNull() && !query.value(2).toString().isEmpty();
        result[QStringLiteral("accuracy")] = attempts > 0
            ? static_cast<double>(attempts - mistakes) / static_cast<double>(attempts)
            : 0.0;
        result[QStringLiteral("lastAttemptAt")] = query.value(3).toString();
    }
    return result;
}

void ProgressBackend::recordCheck(const QString &lessonId, int index, bool correct)
{
    if (!m_ready || lessonId.isEmpty() || index < 0)
        return;

    int previous = 0;
    {
        QSqlQuery query(m_db);
        query.prepare(QStringLiteral("SELECT correct FROM checks WHERE lesson_id = ? AND check_index = ?"));
        query.addBindValue(lessonId);
        query.addBindValue(index);
        if (query.exec() && query.next())
            previous = query.value(0).toInt();
    }

    const QString ref = QStringLiteral("%1#%2").arg(lessonId).arg(index);
    QSqlQuery query(m_db);
    if (correct) {
        query.prepare(QStringLiteral(
            "INSERT INTO checks(lesson_id, check_index, correct, answered_at) VALUES(?, ?, 1, ?) "
            "ON CONFLICT(lesson_id, check_index) DO UPDATE SET correct = 1, answered_at = excluded.answered_at"));
        query.addBindValue(lessonId);
        query.addBindValue(index);
        query.addBindValue(nowIso());
        query.exec();
        if (previous != 1)
            logActivityIfNew(QStringLiteral("check"), ref, QStringLiteral("Passed a knowledge check"));
    } else if (previous == 0) {
        query.prepare(QStringLiteral(
            "INSERT OR IGNORE INTO checks(lesson_id, check_index, correct, answered_at) VALUES(?, ?, 0, ?)"));
        query.addBindValue(lessonId);
        query.addBindValue(index);
        query.addBindValue(nowIso());
        query.exec();
    }
    refreshStats();
}

int ProgressBackend::checkState(const QString &lessonId, int index) const
{
    if (!m_ready)
        return 0;
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("SELECT correct FROM checks WHERE lesson_id = ? AND check_index = ?"));
    query.addBindValue(lessonId);
    query.addBindValue(index);
    if (query.exec() && query.next())
        return query.value(0).toInt() ? 1 : 2;
    return 0;
}

QVariantList ProgressBackend::activityHeatmap(int days) const
{
    days = qBound(1, days, 120);
    QHash<QString, int> counts;
    if (m_ready) {
        QSqlQuery query(m_db);
        query.prepare(QStringLiteral("SELECT day, COUNT(*) FROM activity GROUP BY day"));
        if (query.exec()) {
            while (query.next())
                counts.insert(query.value(0).toString(), query.value(1).toInt());
        }
    }

    QVariantList result;
    const QDate today = QDate::currentDate();
    for (int offset = days - 1; offset >= 0; --offset) {
        const QDate day = today.addDays(-offset);
        const QString key = day.toString(Qt::ISODate);
        QVariantMap item;
        item[QStringLiteral("day")] = key;
        item[QStringLiteral("count")] = counts.value(key, 0);
        item[QStringLiteral("label")] = day.toString(QStringLiteral("ddd"));
        item[QStringLiteral("isToday")] = offset == 0;
        result.append(item);
    }
    return result;
}

QString ProgressBackend::exportJson(const QUrl &url)
{
    if (!m_ready)
        return QStringLiteral("Progress database is not open.");
    const QString path = url.toLocalFile();
    if (path.isEmpty())
        return QStringLiteral("Invalid export destination.");

    QJsonObject root;
    root[QStringLiteral("format")] = QStringLiteral("cpp-academy-progress");
    root[QStringLiteral("version")] = 1;
    root[QStringLiteral("exportedAt")] = nowIso();

    QJsonArray lessons;
    {
        QSqlQuery q(m_db);
        q.exec(QStringLiteral("SELECT id, completed_at FROM lessons ORDER BY completed_at"));
        while (q.next()) {
            QJsonObject o;
            o[QStringLiteral("id")] = q.value(0).toString();
            o[QStringLiteral("completedAt")] = q.value(1).toString();
            lessons.append(o);
        }
    }
    root[QStringLiteral("lessons")] = lessons;

    QJsonArray exercises;
    {
        QSqlQuery q(m_db);
        q.exec(QStringLiteral("SELECT id, attempts, mistakes, completed_at, last_attempt_at FROM exercises"));
        while (q.next()) {
            QJsonObject o;
            o[QStringLiteral("id")] = q.value(0).toString();
            o[QStringLiteral("attempts")] = q.value(1).toInt();
            o[QStringLiteral("mistakes")] = q.value(2).toInt();
            o[QStringLiteral("completedAt")] = q.value(3).toString();
            o[QStringLiteral("lastAttemptAt")] = q.value(4).toString();
            exercises.append(o);
        }
    }
    root[QStringLiteral("exercises")] = exercises;

    QJsonArray projects;
    {
        QSqlQuery q(m_db);
        q.exec(QStringLiteral("SELECT id, completed_at FROM projects ORDER BY completed_at"));
        while (q.next()) {
            QJsonObject o;
            o[QStringLiteral("id")] = q.value(0).toString();
            o[QStringLiteral("completedAt")] = q.value(1).toString();
            projects.append(o);
        }
    }
    root[QStringLiteral("projects")] = projects;

    QJsonArray checks;
    {
        QSqlQuery q(m_db);
        q.exec(QStringLiteral("SELECT lesson_id, check_index, correct, answered_at FROM checks"));
        while (q.next()) {
            QJsonObject o;
            o[QStringLiteral("lessonId")] = q.value(0).toString();
            o[QStringLiteral("index")] = q.value(1).toInt();
            o[QStringLiteral("correct")] = q.value(2).toInt() != 0;
            o[QStringLiteral("answeredAt")] = q.value(3).toString();
            checks.append(o);
        }
    }
    root[QStringLiteral("checks")] = checks;

    QJsonArray activity;
    {
        QSqlQuery q(m_db);
        q.exec(QStringLiteral("SELECT day, ts, kind, ref, detail FROM activity ORDER BY id"));
        while (q.next()) {
            QJsonObject o;
            o[QStringLiteral("day")] = q.value(0).toString();
            o[QStringLiteral("ts")] = q.value(1).toString();
            o[QStringLiteral("kind")] = q.value(2).toString();
            o[QStringLiteral("ref")] = q.value(3).toString();
            o[QStringLiteral("detail")] = q.value(4).toString();
            activity.append(o);
        }
    }
    root[QStringLiteral("activity")] = activity;

    QJsonArray snippets;
    {
        QSqlQuery q(m_db);
        q.exec(QStringLiteral("SELECT title, code, created_at, updated_at FROM snippets ORDER BY id"));
        while (q.next()) {
            QJsonObject o;
            o[QStringLiteral("title")] = q.value(0).toString();
            o[QStringLiteral("code")] = q.value(1).toString();
            o[QStringLiteral("createdAt")] = q.value(2).toString();
            o[QStringLiteral("updatedAt")] = q.value(3).toString();
            snippets.append(o);
        }
    }
    root[QStringLiteral("snippets")] = snippets;

    QDir().mkpath(QFileInfo(path).absolutePath());
    QSaveFile file(path);
    if (!file.open(QIODevice::WriteOnly)) {
        return QStringLiteral("Cannot write %1: %2").arg(path, file.errorString());
    }
    file.write(QJsonDocument(root).toJson(QJsonDocument::Indented));
    if (!file.commit())
        return QStringLiteral("Cannot finish writing %1: %2").arg(path, file.errorString());
    return {};
}

QString ProgressBackend::backupDatabase(const QUrl &url)
{
    if (!m_ready)
        return QStringLiteral("Progress database is not open.");
    const QString path = url.toLocalFile();
    if (path.isEmpty())
        return QStringLiteral("Invalid backup destination.");
    QDir().mkpath(QFileInfo(path).absolutePath());
    if (QFile::exists(path) && !QFile::remove(path))
        return QStringLiteral("Cannot replace existing file: %1").arg(path);

    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("VACUUM INTO ?"));
    query.addBindValue(path);
    if (!query.exec())
        return QStringLiteral("Backup failed: %1").arg(query.lastError().text());
    return {};
}

QString ProgressBackend::importJson(const QUrl &url)
{
    if (!m_ready)
        return QStringLiteral("Progress database is not open.");
    const QString path = url.toLocalFile();
    if (path.isEmpty())
        return QStringLiteral("Invalid import file.");
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return QStringLiteral("Cannot open %1: %2").arg(path, file.errorString());
    if (file.size() > 32 * 1024 * 1024)
        return QStringLiteral("Import file is too large.");

    QJsonParseError parseError;
    const QJsonDocument doc = QJsonDocument::fromJson(file.readAll(), &parseError);
    if (parseError.error != QJsonParseError::NoError || !doc.isObject())
        return QStringLiteral("Not a valid JSON file: %1").arg(parseError.errorString());
    const QJsonObject root = doc.object();
    if (root.value(QStringLiteral("format")).toString() != QStringLiteral("cpp-academy-progress"))
        return QStringLiteral("This file is not a C++ Academy progress export.");

    if (!m_db.transaction())
        return QStringLiteral("Cannot start database transaction: %1").arg(m_db.lastError().text());

    auto fail = [this](const QString &message) {
        m_db.rollback();
        return message;
    };

    const QStringList tables = {QStringLiteral("lessons"), QStringLiteral("exercises"),
                                QStringLiteral("projects"), QStringLiteral("checks"),
                                QStringLiteral("activity"), QStringLiteral("snippets")};
    for (const QString &table : tables) {
        QSqlQuery query(m_db);
        if (!query.exec(QStringLiteral("DELETE FROM %1").arg(table)))
            return fail(QStringLiteral("Cannot clear %1: %2").arg(table, query.lastError().text()));
    }

    {
        QSqlQuery insert(m_db);
        insert.prepare(QStringLiteral("INSERT INTO lessons(id, completed_at) VALUES(?, ?)"));
        for (const QJsonValue &value : root.value(QStringLiteral("lessons")).toArray()) {
            const QJsonObject o = value.toObject();
            if (o.value(QStringLiteral("id")).toString().isEmpty())
                return fail(QStringLiteral("Invalid lesson entry in import file."));
            insert.addBindValue(o.value(QStringLiteral("id")).toString());
            insert.addBindValue(o.value(QStringLiteral("completedAt")).toString(isoNow()));
            if (!insert.exec())
                return fail(insert.lastError().text());
        }
    }

    {
        QSqlQuery insert(m_db);
        insert.prepare(QStringLiteral(
            "INSERT OR REPLACE INTO exercises(id, attempts, mistakes, completed_at, last_attempt_at) "
            "VALUES(?, ?, ?, ?, ?)"));
        for (const QJsonValue &value : root.value(QStringLiteral("exercises")).toArray()) {
            const QJsonObject o = value.toObject();
            if (o.value(QStringLiteral("id")).toString().isEmpty())
                return fail(QStringLiteral("Invalid exercise entry in import file."));
            insert.addBindValue(o.value(QStringLiteral("id")).toString());
            insert.addBindValue(qMax(0, o.value(QStringLiteral("attempts")).toInt()));
            insert.addBindValue(qMax(0, o.value(QStringLiteral("mistakes")).toInt()));
            const QString completedAt = o.value(QStringLiteral("completedAt")).toString();
            insert.addBindValue(completedAt.isEmpty() ? QVariant(QMetaType(QMetaType::QString)) : QVariant(completedAt));
            insert.addBindValue(o.value(QStringLiteral("lastAttemptAt")).toString());
            if (!insert.exec())
                return fail(insert.lastError().text());
        }
    }

    {
        QSqlQuery insert(m_db);
        insert.prepare(QStringLiteral("INSERT OR REPLACE INTO projects(id, completed_at) VALUES(?, ?)"));
        for (const QJsonValue &value : root.value(QStringLiteral("projects")).toArray()) {
            const QJsonObject o = value.toObject();
            if (o.value(QStringLiteral("id")).toString().isEmpty())
                return fail(QStringLiteral("Invalid project entry in import file."));
            insert.addBindValue(o.value(QStringLiteral("id")).toString());
            insert.addBindValue(o.value(QStringLiteral("completedAt")).toString(isoNow()));
            if (!insert.exec())
                return fail(insert.lastError().text());
        }
    }

    {
        QSqlQuery insert(m_db);
        insert.prepare(QStringLiteral(
            "INSERT OR REPLACE INTO checks(lesson_id, check_index, correct, answered_at) VALUES(?, ?, ?, ?)"));
        for (const QJsonValue &value : root.value(QStringLiteral("checks")).toArray()) {
            const QJsonObject o = value.toObject();
            insert.addBindValue(o.value(QStringLiteral("lessonId")).toString());
            insert.addBindValue(o.value(QStringLiteral("index")).toInt());
            insert.addBindValue(o.value(QStringLiteral("correct")).toBool() ? 1 : 0);
            insert.addBindValue(o.value(QStringLiteral("answeredAt")).toString(isoNow()));
            if (!insert.exec())
                return fail(insert.lastError().text());
        }
    }

    {
        QSqlQuery insert(m_db);
        insert.prepare(QStringLiteral(
            "INSERT INTO activity(day, ts, kind, ref, detail) VALUES(?, ?, ?, ?, ?)"));
        for (const QJsonValue &value : root.value(QStringLiteral("activity")).toArray()) {
            const QJsonObject o = value.toObject();
            QString day = o.value(QStringLiteral("day")).toString();
            const QString ts = o.value(QStringLiteral("ts")).toString(isoNow());
            if (day.isEmpty())
                day = QDate::fromString(ts.left(10), Qt::ISODate).toString(Qt::ISODate);
            if (day.isEmpty())
                day = todayIso();
            insert.addBindValue(day);
            insert.addBindValue(ts);
            insert.addBindValue(o.value(QStringLiteral("kind")).toString(QStringLiteral("import")));
            insert.addBindValue(o.value(QStringLiteral("ref")).toString());
            insert.addBindValue(o.value(QStringLiteral("detail")).toString());
            if (!insert.exec())
                return fail(insert.lastError().text());
        }
    }

    {
        QSqlQuery insert(m_db);
        insert.prepare(QStringLiteral(
            "INSERT INTO snippets(title, code, created_at, updated_at) VALUES(?, ?, ?, ?)"));
        for (const QJsonValue &value : root.value(QStringLiteral("snippets")).toArray()) {
            const QJsonObject o = value.toObject();
            const QString title = o.value(QStringLiteral("title")).toString().trimmed();
            if (title.isEmpty())
                continue;
            insert.addBindValue(title);
            insert.addBindValue(o.value(QStringLiteral("code")).toString());
            insert.addBindValue(o.value(QStringLiteral("createdAt")).toString(isoNow()));
            insert.addBindValue(o.value(QStringLiteral("updatedAt")).toString(isoNow()));
            if (!insert.exec())
                return fail(insert.lastError().text());
        }
    }

    if (!m_db.commit())
        return fail(QStringLiteral("Cannot commit import: %1").arg(m_db.lastError().text()));

    refreshStats();
    refreshSnippets();
    return {};
}

QString ProgressBackend::resetProgress()
{
    if (!m_ready)
        return QStringLiteral("Progress database is not open.");
    if (!m_db.transaction())
        return m_db.lastError().text();
    const QStringList tables = {QStringLiteral("lessons"), QStringLiteral("exercises"),
                                QStringLiteral("projects"), QStringLiteral("checks"),
                                QStringLiteral("activity")};
    for (const QString &table : tables) {
        QSqlQuery query(m_db);
        if (!query.exec(QStringLiteral("DELETE FROM %1").arg(table))) {
            const QString error = query.lastError().text();
            m_db.rollback();
            return error;
        }
    }
    if (!m_db.commit())
        return m_db.lastError().text();
    refreshStats();
    return {};
}

void ProgressBackend::openDataFolder()
{
    const QString folder = QFileInfo(m_databasePath).absolutePath();
    QDir().mkpath(folder);
    QDesktopServices::openUrl(QUrl::fromLocalFile(folder));
}

int ProgressBackend::saveSnippet(const QString &title, const QString &code)
{
    if (!m_ready)
        return 0;
    const QString cleanTitle = title.trimmed().isEmpty() ? QStringLiteral("Untitled snippet") : title.trimmed();
    const QString now = nowIso();
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral(
        "INSERT INTO snippets(title, code, created_at, updated_at) VALUES(?, ?, ?, ?)"));
    query.addBindValue(cleanTitle);
    query.addBindValue(code);
    query.addBindValue(now);
    query.addBindValue(now);
    if (!query.exec()) {
        qWarning() << "[db] saveSnippet failed:" << query.lastError().text();
        return 0;
    }
    const int id = query.lastInsertId().toInt();
    refreshSnippets();
    return id;
}

bool ProgressBackend::updateSnippet(int id, const QString &title, const QString &code)
{
    if (!m_ready || id <= 0)
        return false;
    const QString cleanTitle = title.trimmed().isEmpty() ? QStringLiteral("Untitled snippet") : title.trimmed();
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("UPDATE snippets SET title = ?, code = ?, updated_at = ? WHERE id = ?"));
    query.addBindValue(cleanTitle);
    query.addBindValue(code);
    query.addBindValue(nowIso());
    query.addBindValue(id);
    if (!query.exec())
        return false;
    refreshSnippets();
    return true;
}

bool ProgressBackend::deleteSnippet(int id)
{
    if (!m_ready || id <= 0)
        return false;
    QSqlQuery query(m_db);
    query.prepare(QStringLiteral("DELETE FROM snippets WHERE id = ?"));
    query.addBindValue(id);
    if (!query.exec())
        return false;
    refreshSnippets();
    return true;
}
