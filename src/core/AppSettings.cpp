// SPDX-License-Identifier: AGPL-3.0-only
#include "AppSettings.h"

#include <algorithm>

namespace {
constexpr auto kAccentKey = "appearance/accent";
constexpr auto kFontKey = "editor/fontSize";
constexpr auto kSpeedKey = "animation/speed";
constexpr auto kCompilerKey = "compiler/path";
constexpr auto kLastCodeKey = "playground/lastCode";
constexpr auto kLastCodeTitleKey = "playground/lastCodeTitle";
constexpr auto kReduceMotionKey = "appearance/reduceMotion";
} // namespace

AppSettings::AppSettings(QObject *parent)
    : QObject(parent)
    , m_accent(m_settings.value(kAccentKey, QStringLiteral("indigo")).toString())
    , m_editorFontSize(std::clamp(m_settings.value(kFontKey, 14).toInt(), 10, 24))
    , m_animationSpeed(std::clamp(m_settings.value(kSpeedKey, 1.0).toDouble(), 0.5, 3.0))
    , m_compilerPath(m_settings.value(kCompilerKey).toString())
    , m_lastCode(m_settings.value(kLastCodeKey).toString())
    , m_lastCodeTitle(m_settings.value(kLastCodeTitleKey).toString())
    , m_reduceMotion(m_settings.value(kReduceMotionKey, false).toBool())
{
}

QString AppSettings::accent() const
{
    return m_accent;
}

QColor AppSettings::accentColor() const
{
    if (m_accent == QStringLiteral("teal"))
        return QColor(QStringLiteral("#2DD4BF"));
    if (m_accent == QStringLiteral("amber"))
        return QColor(QStringLiteral("#F5B84D"));
    if (m_accent == QStringLiteral("rose"))
        return QColor(QStringLiteral("#FB7185"));
    return QColor(QStringLiteral("#6C8CFF"));
}

int AppSettings::editorFontSize() const
{
    return m_editorFontSize;
}

double AppSettings::animationSpeed() const
{
    return m_animationSpeed;
}

QString AppSettings::compilerPath() const
{
    return m_compilerPath;
}

QString AppSettings::lastCode() const
{
    return m_lastCode;
}

QString AppSettings::lastCodeTitle() const
{
    return m_lastCodeTitle;
}

bool AppSettings::reduceMotion() const
{
    return m_reduceMotion;
}

void AppSettings::setAccent(const QString &value)
{
    if (value == m_accent)
        return;
    if (value != QStringLiteral("indigo") && value != QStringLiteral("teal")
        && value != QStringLiteral("amber") && value != QStringLiteral("rose"))
        return;
    m_accent = value;
    persist(kAccentKey, value);
    emit accentChanged();
}

void AppSettings::setEditorFontSize(int value)
{
    value = std::clamp(value, 10, 24);
    if (value == m_editorFontSize)
        return;
    m_editorFontSize = value;
    persist(kFontKey, value);
    emit editorFontSizeChanged();
}

void AppSettings::setAnimationSpeed(double value)
{
    value = std::clamp(value, 0.5, 3.0);
    if (qFuzzyCompare(value, m_animationSpeed))
        return;
    m_animationSpeed = value;
    persist(kSpeedKey, value);
    emit animationSpeedChanged();
}

void AppSettings::setCompilerPath(const QString &value)
{
    if (value == m_compilerPath)
        return;
    m_compilerPath = value;
    persist(kCompilerKey, value);
    emit compilerPathChanged();
}

void AppSettings::setLastCode(const QString &value)
{
    if (value == m_lastCode)
        return;
    m_lastCode = value;
    persist(kLastCodeKey, value);
    emit lastCodeChanged();
}

void AppSettings::setLastCodeTitle(const QString &value)
{
    if (value == m_lastCodeTitle)
        return;
    m_lastCodeTitle = value;
    persist(kLastCodeTitleKey, value);
    emit lastCodeTitleChanged();
}

void AppSettings::setReduceMotion(bool value)
{
    if (value == m_reduceMotion)
        return;
    m_reduceMotion = value;
    persist(kReduceMotionKey, value);
    emit reduceMotionChanged();
}

void AppSettings::persist(const QString &key, const QVariant &value)
{
    m_settings.setValue(key, value);
    m_settings.sync();
}
