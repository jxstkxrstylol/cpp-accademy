// SPDX-License-Identifier: AGPL-3.0-only
#pragma once

#include <QObject>
#include <QSyntaxHighlighter>
#include <QTextCharFormat>

class CppHighlighter : public QSyntaxHighlighter
{
    Q_OBJECT
public:
    explicit CppHighlighter(QTextDocument *document);

protected:
    void highlightBlock(const QString &text) override;

private:
    QTextCharFormat keywordFormat;
    QTextCharFormat typeFormat;
    QTextCharFormat stdFormat;
    QTextCharFormat stringFormat;
    QTextCharFormat numberFormat;
    QTextCharFormat commentFormat;
    QTextCharFormat preprocessorFormat;
    QTextCharFormat functionFormat;
};

class EditorSupport : public QObject
{
    Q_OBJECT
public:
    explicit EditorSupport(QObject *parent = nullptr);

    Q_INVOKABLE bool attach(QObject *quickTextDocument);
};
