// SPDX-License-Identifier: AGPL-3.0-only
#include "EditorSupport.h"

#include <QColor>
#include <QFont>
#include <QQuickTextDocument>
#include <QSet>
#include <QTextDocument>

namespace {
bool isIdentifierStart(QChar c)
{
    return c.isLetter() || c == QLatin1Char('_');
}

bool isIdentifierPart(QChar c)
{
    return c.isLetterOrNumber() || c == QLatin1Char('_');
}
} // namespace

CppHighlighter::CppHighlighter(QTextDocument *document)
    : QSyntaxHighlighter(document)
{

    keywordFormat.setForeground(QColor(QStringLiteral("#C792EA")));
    keywordFormat.setFontWeight(QFont::Medium);

    typeFormat.setForeground(QColor(QStringLiteral("#4FC1FF")));
    stdFormat.setForeground(QColor(QStringLiteral("#4EC9B0")));
    stringFormat.setForeground(QColor(QStringLiteral("#A5D6A7")));
    numberFormat.setForeground(QColor(QStringLiteral("#F5B84D")));
    commentFormat.setForeground(QColor(QStringLiteral("#6B7280")));
    commentFormat.setFontItalic(true);
    preprocessorFormat.setForeground(QColor(QStringLiteral("#F78FB3")));
    functionFormat.setForeground(QColor(QStringLiteral("#82AAFF")));
}

void CppHighlighter::highlightBlock(const QString &text)
{
    static const QSet<QString> keywords = {
        QStringLiteral("alignas"), QStringLiteral("alignof"), QStringLiteral("and"),
        QStringLiteral("and_eq"), QStringLiteral("asm"), QStringLiteral("auto"),
        QStringLiteral("bitand"), QStringLiteral("bitor"), QStringLiteral("break"),
        QStringLiteral("case"), QStringLiteral("catch"), QStringLiteral("class"),
        QStringLiteral("compl"), QStringLiteral("concept"), QStringLiteral("const"),
        QStringLiteral("consteval"), QStringLiteral("constexpr"), QStringLiteral("constinit"),
        QStringLiteral("const_cast"), QStringLiteral("continue"), QStringLiteral("co_await"),
        QStringLiteral("co_return"), QStringLiteral("co_yield"), QStringLiteral("decltype"),
        QStringLiteral("default"), QStringLiteral("delete"), QStringLiteral("do"),
        QStringLiteral("dynamic_cast"), QStringLiteral("else"), QStringLiteral("enum"),
        QStringLiteral("explicit"), QStringLiteral("export"), QStringLiteral("extern"),
        QStringLiteral("false"), QStringLiteral("for"), QStringLiteral("friend"),
        QStringLiteral("goto"), QStringLiteral("if"), QStringLiteral("inline"),
        QStringLiteral("mutable"), QStringLiteral("namespace"), QStringLiteral("new"),
        QStringLiteral("noexcept"), QStringLiteral("not"), QStringLiteral("not_eq"),
        QStringLiteral("nullptr"), QStringLiteral("operator"), QStringLiteral("or"),
        QStringLiteral("or_eq"), QStringLiteral("private"), QStringLiteral("protected"),
        QStringLiteral("public"), QStringLiteral("register"), QStringLiteral("reinterpret_cast"),
        QStringLiteral("requires"), QStringLiteral("return"), QStringLiteral("sizeof"),
        QStringLiteral("static"), QStringLiteral("static_assert"), QStringLiteral("static_cast"),
        QStringLiteral("struct"), QStringLiteral("switch"), QStringLiteral("template"),
        QStringLiteral("this"), QStringLiteral("thread_local"), QStringLiteral("throw"),
        QStringLiteral("true"), QStringLiteral("try"), QStringLiteral("typedef"),
        QStringLiteral("typeid"), QStringLiteral("typename"), QStringLiteral("union"),
        QStringLiteral("using"), QStringLiteral("virtual"), QStringLiteral("volatile"),
        QStringLiteral("while"), QStringLiteral("xor"), QStringLiteral("xor_eq")
    };

    static const QSet<QString> types = {
        QStringLiteral("bool"), QStringLiteral("char"), QStringLiteral("char8_t"),
        QStringLiteral("char16_t"), QStringLiteral("char32_t"), QStringLiteral("double"),
        QStringLiteral("float"), QStringLiteral("int"), QStringLiteral("long"),
        QStringLiteral("short"), QStringLiteral("signed"), QStringLiteral("unsigned"),
        QStringLiteral("void"), QStringLiteral("wchar_t"), QStringLiteral("size_t"),
        QStringLiteral("ptrdiff_t"), QStringLiteral("int8_t"), QStringLiteral("int16_t"),
        QStringLiteral("int32_t"), QStringLiteral("int64_t"), QStringLiteral("uint8_t"),
        QStringLiteral("uint16_t"), QStringLiteral("uint32_t"), QStringLiteral("uint64_t"),
        QStringLiteral("intptr_t"), QStringLiteral("uintptr_t"), QStringLiteral("std"),
        QStringLiteral("string"), QStringLiteral("string_view"), QStringLiteral("vector"),
        QStringLiteral("array"), QStringLiteral("span"), QStringLiteral("map"),
        QStringLiteral("unordered_map"), QStringLiteral("set"), QStringLiteral("optional"),
        QStringLiteral("expected"), QStringLiteral("unique_ptr"), QStringLiteral("shared_ptr"),
        QStringLiteral("uint64_t"), QStringLiteral("uintptr_t"), QStringLiteral("uint8_t")
    };

    static const QSet<QString> stdNames = {
        QStringLiteral("std"), QStringLiteral("string"), QStringLiteral("string_view"),
        QStringLiteral("vector"), QStringLiteral("array"), QStringLiteral("span"),
        QStringLiteral("map"), QStringLiteral("unordered_map"), QStringLiteral("set"),
        QStringLiteral("optional"), QStringLiteral("expected"), QStringLiteral("unique_ptr"),
        QStringLiteral("shared_ptr"), QStringLiteral("weak_ptr"), QStringLiteral("format"),
        QStringLiteral("print"), QStringLiteral("println"), QStringLiteral("cout"),
        QStringLiteral("cin"), QStringLiteral("cerr"), QStringLiteral("endl"), QStringLiteral("move"),
        QStringLiteral("forward"), QStringLiteral("byte"), QStringLiteral("byteswap"),
        QStringLiteral("to_underlying"), QStringLiteral("endian"), QStringLiteral("ranges")
    };

    setCurrentBlockState(0);
    const int previousState = previousBlockState();
    int i = 0;

    if (previousState == 1) {
        const int end = text.indexOf(QStringLiteral("*/"));
        if (end == -1) {
            setFormat(0, text.size(), commentFormat);
            setCurrentBlockState(1);
            return;
        }
        setFormat(0, end + 2, commentFormat);
        i = end + 2;
    }

    int codeStart = i;
    while (i < text.size() && text.at(i).isSpace())
        ++i;
    if (i < text.size() && text.at(i) == QLatin1Char('#')) {
        setFormat(codeStart, text.size() - codeStart, preprocessorFormat);
        return;
    }

    while (i < text.size()) {
        const QChar c = text.at(i);
        const QChar next = (i + 1 < text.size()) ? text.at(i + 1) : QChar();

        if (c == QLatin1Char('/') && next == QLatin1Char('/')) {
            setFormat(i, text.size() - i, commentFormat);
            return;
        }

        if (c == QLatin1Char('/') && next == QLatin1Char('*')) {
            const int end = text.indexOf(QStringLiteral("*/"), i + 2);
            if (end == -1) {
                setFormat(i, text.size() - i, commentFormat);
                setCurrentBlockState(1);
                return;
            }
            setFormat(i, end + 2 - i, commentFormat);
            i = end + 2;
            continue;
        }

        if (c == QLatin1Char('"')) {
            int j = i + 1;
            while (j < text.size()) {
                if (text.at(j) == QLatin1Char('\\')) {
                    j += 2;
                    continue;
                }
                if (text.at(j) == QLatin1Char('"')) {
                    ++j;
                    break;
                }
                ++j;
            }
            j = qMin(j, text.size());
            setFormat(i, j - i, stringFormat);
            i = j;
            continue;
        }

        if (c == QLatin1Char('\'')) {
            int j = i + 1;
            while (j < text.size()) {
                if (text.at(j) == QLatin1Char('\\')) {
                    j += 2;
                    continue;
                }
                if (text.at(j) == QLatin1Char('\'')) {
                    ++j;
                    break;
                }
                ++j;
            }
            j = qMin(j, text.size());
            setFormat(i, j - i, stringFormat);
            i = j;
            continue;
        }

        if (c.isDigit()) {
            int j = i + 1;
            while (j < text.size()) {
                const QChar d = text.at(j);
                if (d.isLetterOrNumber() || d == QLatin1Char('\'') || d == QLatin1Char('.')) {
                    ++j;
                } else if ((d == QLatin1Char('+') || d == QLatin1Char('-'))
                           && j > i
                           && (text.at(j - 1) == QLatin1Char('e') || text.at(j - 1) == QLatin1Char('E')
                               || text.at(j - 1) == QLatin1Char('p') || text.at(j - 1) == QLatin1Char('P'))) {
                    ++j;
                } else {
                    break;
                }
            }
            setFormat(i, j - i, numberFormat);
            i = j;
            continue;
        }

        if (isIdentifierStart(c)) {
            int j = i + 1;
            while (j < text.size() && isIdentifierPart(text.at(j)))
                ++j;
            const QString word = text.mid(i, j - i);
            if (stdNames.contains(word)) {
                setFormat(i, j - i, stdFormat);
            } else if (types.contains(word)) {
                setFormat(i, j - i, typeFormat);
            } else if (keywords.contains(word)) {
                setFormat(i, j - i, keywordFormat);
            } else {
                int k = j;
                while (k < text.size() && text.at(k).isSpace())
                    ++k;
                if (k < text.size() && text.at(k) == QLatin1Char('('))
                    setFormat(i, j - i, functionFormat);
            }
            i = j;
            continue;
        }

        ++i;
    }
}

EditorSupport::EditorSupport(QObject *parent)
    : QObject(parent)
{
}

bool EditorSupport::attach(QObject *quickTextDocument)
{
    auto *quickDocument = qobject_cast<QQuickTextDocument *>(quickTextDocument);
    if (!quickDocument || !quickDocument->textDocument())
        return false;
    if (quickDocument->findChild<CppHighlighter *>(QString(), Qt::FindDirectChildrenOnly))
        return true;
    auto *highlighter = new CppHighlighter(quickDocument->textDocument());
    highlighter->setParent(quickDocument);
    return true;
}
