// SPDX-License-Identifier: AGPL-3.0-only
#pragma once

#include <QColor>
#include <QObject>
#include <QSettings>
#include <QString>

class AppSettings : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString accent READ accent WRITE setAccent NOTIFY accentChanged)
    Q_PROPERTY(QColor accentColor READ accentColor NOTIFY accentChanged)
    Q_PROPERTY(int editorFontSize READ editorFontSize WRITE setEditorFontSize NOTIFY editorFontSizeChanged)
    Q_PROPERTY(double animationSpeed READ animationSpeed WRITE setAnimationSpeed NOTIFY animationSpeedChanged)
    Q_PROPERTY(QString compilerPath READ compilerPath WRITE setCompilerPath NOTIFY compilerPathChanged)
    Q_PROPERTY(QString lastCode READ lastCode WRITE setLastCode NOTIFY lastCodeChanged)
    Q_PROPERTY(QString lastCodeTitle READ lastCodeTitle WRITE setLastCodeTitle NOTIFY lastCodeTitleChanged)
    Q_PROPERTY(bool reduceMotion READ reduceMotion WRITE setReduceMotion NOTIFY reduceMotionChanged)

public:
    explicit AppSettings(QObject *parent = nullptr);

    QString accent() const;
    QColor accentColor() const;
    int editorFontSize() const;
    double animationSpeed() const;
    QString compilerPath() const;
    QString lastCode() const;
    QString lastCodeTitle() const;
    bool reduceMotion() const;

public slots:
    void setAccent(const QString &value);
    void setEditorFontSize(int value);
    void setAnimationSpeed(double value);
    void setCompilerPath(const QString &value);
    void setLastCode(const QString &value);
    void setLastCodeTitle(const QString &value);
    void setReduceMotion(bool value);

signals:
    void accentChanged();
    void editorFontSizeChanged();
    void animationSpeedChanged();
    void compilerPathChanged();
    void lastCodeChanged();
    void lastCodeTitleChanged();
    void reduceMotionChanged();

private:
    void persist(const QString &key, const QVariant &value);

    QSettings m_settings;
    QString m_accent;
    int m_editorFontSize;
    double m_animationSpeed;
    QString m_compilerPath;
    QString m_lastCode;
    QString m_lastCodeTitle;
    bool m_reduceMotion;
};
