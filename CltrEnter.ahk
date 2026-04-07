/*

AutoHotkey script to launch SQL queries with Management Studio
by using CTRL+Enter (as TOAD/SQL Developer) instead of selecting lines and using F5.

Some of the features : 
- launch one unique query (simple or complexe) which is in current line and spread over multiple lines (before and/or after the current one)
- blank lines can be used inside a complex query, only between SELECT / FROM / HAVING / WHERE / UNION ... clause, so symplify the view of the differents parts of the query
- if current line is blank, the script will search for lines before (up to 100 lines before) 

Useful when you have multiple queries in you window and quickly want to launch one of them.
Not done to launch full script of stored procedure/function, as they consist of multiples independants queries. 

You need to have AutoHotkey 2.0 installed to use the script.
Just type AutoHotkey in google to have their web site, download and install their application. It's completefy free and well done.


After decades of Management Studio, when i started using TOAD and SQL Developer some years ago, i completely feel in love of this shortcut.
I was deceived to not be able to do it also in Management Studio, so i decided to write this AutoHotkey script, to have the same functionnality.

Feel free to use and update (just keep my name ...)
For any comments or bugs, don't hesite to contact me :
- email : ghislain.romeo.gatsono@gmail.com
- Linkedin : https://www.linkedin.com/in/gatsono-romeo/


Written by GATSONO Roméo. 
Version 1.3 
Last update : 2026-04-07

*/

#Requires AutoHotkey v2.0
#SingleInstance Force

; CTRL+Enter to activate the script
^Enter::{

    ; backup of the clipboard
    clipboardBackup := A_Clipboard

    ; Check is active application is Management Studio (exe name is Ssms.exe)
    if !WinActive("ahk_exe Ssms.exe")
        return

    ; Retrieve the current editor context with only 2 clipboard copies :
    ctx := GetEditorContextFast()
	; let's check if no text (instance is empty)
    if !IsObject(ctx) {
		; restore of the initial clipboard
        A_Clipboard := clipboardBackup
        return
    }

    ; Split whole SQL editor content in memory
    lines := StrSplit(ctx.fullText, "`n", "`r")
    if (lines.Length = 0) {
        A_Clipboard := clipboardBackup
        return
    }

    currentLineIndex := GetCurrentLineIndexFromPrefix(ctx.prefixText)

    ; Security clamp in case of edge cases around end of file / empty document.
    if (currentLineIndex < 1)
        currentLineIndex := 1
    else if (currentLineIndex > lines.Length)
        currentLineIndex := lines.Length

    ; Let's start by retrieving the beginning of the query
    startLine := RetrieveBeginningOfQueryFast(lines, currentLineIndex)
    if (startLine > 0) {
        ; beginning found, so let's retrieve the end of the query
        endLine := RetrieveEndOfQueryFast(lines, startLine)

        ; Build the query directly from memory instead of copying the selection again
        SQLQuery := BuildQueryFromLines(lines, startLine, endLine)

        ; Check if query is not blank
        if (Trim(SQLQuery) != "") {
            ; Select the query in SQL Editor with a very small number of key strokes
            SelectQueryRange(startLine, endLine)

            ; Query found !
            ; Send F5 to execute the selected query
            Send("{F5}")
        }
    }

    ; restore of the initial clipboard
    A_Clipboard := clipboardBackup

    return
}

; Retrieve beginning of the query
RetrieveBeginningOfQueryFast(lines, currentLineIndex) {

    ; initializing
    nbLines := 0
    idx := currentLineIndex
    candidate := 0

    ; Search upward around current caret.
    ; Important rule: a query start line preceded by a blank/comment area is a valid new query.
    ; This avoids incorrectly jumping to a previous SELECT separated by empty lines.
    while (idx >= 1 && nbLines < 100) {
        currentLineText := NormalizeSqlLine(lines[idx])

        ; GO always separates batches, so nothing can start above it for current query
        if IsGoLine(currentLineText)
            break

        ; Ignore blank and pure comment lines while searching the real SQL start
        if (currentLineText = "" || IsCommentOnlyLine(currentLineText)) {
            idx--
            nbLines++
            continue
        }

        ; A clear start line is our best candidate
        if IsQueryStartLine(currentLineText) {
            candidate := idx

            ; Immediate context matters more than previous significant SQL line.
            ; If line above is blank/comment, we are at the beginning of a distinct query.
            if (idx = 1)
                return idx

            upperLineText := NormalizeSqlLine(lines[idx - 1])
            if (upperLineText = "" || IsCommentOnlyLine(upperLineText))
                return idx
            if IsGoLine(upperLineText)
                return idx
            if IsHardBoundaryLine(upperLineText)
                return idx

            ; Otherwise continue upward : we may be inside a larger multi-line statement.
        }

        ; Hard boundary before finding a valid candidate => stop.
        if (candidate = 0 && IsHardBoundaryLine(currentLineText))
            break

        idx--
        nbLines++
    }

    return candidate
}

; Retrieve end of the query and select all lines
RetrieveEndOfQueryFast(lines, startLine) {

    ; initializing
    nbLines := 0
    idx := startLine
    maxIndex := lines.Length
    lastSqlLine := startLine

    ; loop will stop when finding :
    ; - GO batch separator
    ; - a blank/comment area followed by a new query
    ; - a hard separator line
    ; - last line
    ; - maximum number of lines reached
    while (idx <= maxIndex && nbLines < 100) {

        currentLineText := NormalizeSqlLine(lines[idx])
        nbLines++

        ; GO line is not part of the current query
        if IsGoLine(currentLineText)
            return Max(startLine, idx - 1)

        ; blank / pure comment lines inside a query:
        ; keep them if the next significant line still looks like the same statement,
        ; stop only when a new query / batch clearly starts after the gap.
        if (currentLineText = "" || IsCommentOnlyLine(currentLineText)) {
            nextSig := FindNextSignificantLine(lines, idx + 1)
            if (nextSig = 0)
                return lastSqlLine

            nextLineText := NormalizeSqlLine(lines[nextSig])

            ; New batch / new query / hard boundary => current query stops before the blank/comment area
            if IsGoLine(nextLineText)
                return lastSqlLine
            if IsHardBoundaryLine(nextLineText)
                return lastSqlLine
            if IsQueryStartLine(nextLineText)
                return lastSqlLine

            ; Otherwise keep scanning: blank lines are allowed inside the current query,
            ; including between SELECT-list items or before continuation clauses.
            idx := nextSig
            continue
        }

        ; End markers that are usually separators in this script philosophy
        if IsHardBoundaryLine(currentLineText)
            return Max(startLine, idx - 1)

        ; Track last SQL line belonging to the query
        lastSqlLine := idx

        ; If next significant line starts a new query, stop on current line
        nextSig := FindNextSignificantLine(lines, idx + 1)
        if (nextSig > 0) {
            nextLineText := NormalizeSqlLine(lines[nextSig])
            if IsGoLine(nextLineText)
                return lastSqlLine

            ; Blank lines are handled when idx reaches them, so here we only stop on clear new query starts
            if (nextSig > idx + 1 && IsQueryStartLine(nextLineText))
                return lastSqlLine
        }

        idx++
    }

    ; safety fallback if we hit the 100 lines limit
    return lastSqlLine
}

; Retrieve editor context with only 2 copies to clipboard
GetEditorContextFast() {

    ; 1) Copy from current caret to beginning of document
    A_Clipboard := ""
    Send("^+{Home}")
    if !ClipCopyToVariable(&prefixText, 0.20) {
        Send("{Right}")
        return false
    }

    ; Collapse the selection back to the original caret position.
    ; In standard editors, Right collapses the selection to its end (the original caret).
    Send("{Right}")

    ; 2) Copy full document
    A_Clipboard := ""
    Send("^a")
    if !ClipCopyToVariable(&fullText, 0.30) {
        Send("{Esc}")
        return false
    }

    ; Remove the full-document selection.
    ; We will create the final query selection ourselves after parsing.
    Send("{Esc}")

    return { prefixText: NormalizeEol(prefixText)
           , fullText: NormalizeEol(fullText) }
}

; Copy current selection to clipboard and return its content
ClipCopyToVariable(&output, timeoutSeconds := 0.20) {
    A_Clipboard := ""
    Send("^c")
    if !ClipWait(timeoutSeconds) {
        output := ""
        return false
    }
    output := A_Clipboard
    return true
}

; Normalize end-of-lines to simplify parsing
NormalizeEol(text) {
    text := StrReplace(text, "`r`n", "`n")
    text := StrReplace(text, "`r", "`n")
    return text
}

; Normalize a SQL line for easier tests
NormalizeSqlLine(lineText) {
    return StrUpper(Trim(lineText))
}

; Compute current line index from prefix text (start of file -> caret)
GetCurrentLineIndexFromPrefix(prefixText) {
    if (prefixText = "")
        return 1

    lineIndex := 1
    pos := 1
    while (pos := InStr(prefixText, "`n", false, pos)) {
        lineIndex++
        pos++
    }
    return lineIndex
}

; Build final SQL query from a range of lines
BuildQueryFromLines(lines, startLine, endLine) {
    query := ""
    Loop (endLine - startLine + 1) {
        idx := startLine + A_Index - 1
        if (A_Index > 1)
            query .= "`r`n"
        query .= lines[idx]
    }
    return query
}

; Select all lines of the current query
SelectQueryRange(startLine, endLine) {

    ; Start from beginning of document to make positioning deterministic.
    Send("{Esc}")
    Send("^{Home}")

    if (startLine > 1) {
        Loop (startLine - 1)
            Send("{Down}")
    }

    ; Move to beginning of the first line of the query
    Send("{Home}")

    ; Select from start line to end line
    Send("+{End}")
    if (endLine > startLine) {
        Loop (endLine - startLine)
            Send("+{Down}")
        Send("+{End}")
    }
}

; Find previous non-blank / non-comment line
FindPreviousSignificantLine(lines, startIdx) {
    idx := startIdx
    while (idx >= 1) {
        lineText := NormalizeSqlLine(lines[idx])
        if (lineText != "" && !IsCommentOnlyLine(lineText))
            return idx
        idx--
    }
    return 0
}

; Find next non-blank / non-comment line
FindNextSignificantLine(lines, startIdx) {
    idx := startIdx
    maxIndex := lines.Length
    while (idx <= maxIndex) {
        lineText := NormalizeSqlLine(lines[idx])
        if (lineText != "" && !IsCommentOnlyLine(lineText))
            return idx
        idx++
    }
    return 0
}

; Check if current line can be considered as the beginning of a query
IsQueryStartLine(lineTextUpperTrimmed) {

    ; let's check if the line starts by ; (end of previous query)
    if StartsWithSemicolonBoundary(lineTextUpperTrimmed)
        return true

    ; Starting clauses of a standalone query / statement
    return RegExMatch(lineTextUpperTrimmed
        , "i)^(SELECT|INSERT\s+INTO|DELETE|UPDATE|CREATE|DROP|EXEC(?:UTE)?|ALTER|MERGE|WITH)\b")
}

; Clauses that can legally continue the same query after a blank line
IsContinuationLine(lineTextUpperTrimmed) {
    return RegExMatch(lineTextUpperTrimmed
        , "i)^(FROM|WHERE|GROUP\s+BY|ORDER\s+BY|HAVING|UNION(?:\s+ALL)?|JOIN|INNER\s+JOIN|LEFT(?:\s+OUTER)?\s+JOIN|RIGHT(?:\s+OUTER)?\s+JOIN|FULL(?:\s+OUTER)?\s+JOIN|CROSS\s+JOIN|ON|AND|OR|WHEN|ELSE|END|VALUES|SET|OUTPUT)\b")
}

; Check if current line is only a SQL line comment or block-comment marker
IsCommentOnlyLine(lineTextUpperTrimmed) {
    if (lineTextUpperTrimmed = "")
        return false

    if RegExMatch(lineTextUpperTrimmed, "^(--|/\*|\*/|\*)")
        return true

    return false
}

; GO is a batch separator in SQL Server and must not be selected with the query
IsGoLine(lineTextUpperTrimmed) {
    return RegExMatch(lineTextUpperTrimmed, "^GO(?:\s+\d+)?$")
}

; Boundary lines that should stop selection when met as standalone lines
IsHardBoundaryLine(lineTextUpperTrimmed) {
    if StartsWithSemicolonBoundary(lineTextUpperTrimmed)
        return true
    if IsGoLine(lineTextUpperTrimmed)
        return true
    return false
}

; Original script behaviour : a line starting with ; is a separator / end marker
StartsWithSemicolonBoundary(lineTextUpperTrimmed) {
    return RegExMatch(lineTextUpperTrimmed, "^;($|\s)")
}
