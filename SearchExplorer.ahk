; Search Explorer - included by Website Launcher.ahk

; 🔍 Search Explorer Module — Lazy Loaded
ShowSearchExplorer(*) {
    global gResults := []
    global pendingTerm := "", saveTimer := ""
    static searchGui := ""
    if IsObject(searchGui) {
        searchGui.Show()
        return
    }

    ; 📁 Ensure Data folder and history file exist
    historyFile := "Data\SearchHistory.txt"
    if !FileExist("Data")
        DirCreate("Data")
    if !FileExist(historyFile)
        FileAppend("", historyFile)

    ; 🔄 Load search history
    global searchHistory := []
    Loop Read, historyFile {
        if (A_LoopReadLine != "")
            searchHistory.Push(A_LoopReadLine)
    }

    searchGui := Gui("+Resize +MaximizeBox +MinSize800x500", "Search Explorer")
    searchGui.BackColor := "0x0B161D"
    searchGui.MarginX := 20
    searchGui.MarginY := 20
    searchGui.SetFont("s12", "Segoe UI")

    ; 🔍 Search box
    global searchField := searchGui.Add("Edit", "w450 h30 +Background0x1E1E1E +cWhite", "")
    searchField.SetFont("s12", "Segoe UI")
    searchField.OnEvent("Change", (*) => SetTimer(DelayedLiveSearch, -150))
    try DllCall("uxtheme\SetWindowTheme", "Ptr", searchField.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)

    ; 🧘‍♂️ Search History dropdown
    global historyDropdown := searchGui.Add("DropDownList", "x+10 w300 r10 +cWhite Background0x1A1F2B")
    RefreshSearchHistoryDropdown()
    historyDropdown.OnEvent("Change", (*) => (
        searchField.Value := historyDropdown.Text,
        SetTimer(DelayedLiveSearch, -1)
    ))
    historyDropdown.OnEvent("ContextMenu", ShowHistoryContextMenu)

    ; ❓ Help button (text-based)
    global searchHelpBtn := searchGui.Add("Text", "x+19 y23 w22 h22 +Border +Background0x1B2A3A +c0x4FC3F7 +Center", "❓")
    searchHelpBtn.SetFont("s10", "Segoe UI")
    searchHelpBtn.OnEvent("Click", (*) => ShowSearchHelp())

    ; 💾 Export button (text-based)
    global exportResultsBtn := searchGui.Add("Text", "x+17 w22 h22 +Border +Background0x1B3A2F +c0x03FA98 +Center", "💾")
    exportResultsBtn.SetFont("s10", "Segoe UI")
    exportResultsBtn.OnEvent("Click", ExportSearchResults)
	
    ; 🕽️ Scope dropdown
    global searchScope := searchGui.Add("DropDownList", "x482 w150 +cWhite Background0x1A1F2B", ["Site Name/URL", "Comments", "Everywhere"])
    searchScope.Choose(1)
    searchScope.OnEvent("Change", (*) => SetTimer(DelayedLiveSearch, -1))
	
    ; 🛠️ Manage History popup button (text-based)
    global manageHistBtn := searchGui.Add("Text", "x+44 w50 h30 +Border +Background0x1A2744 +c0x4FC3F7 +Center", "🧹📜")
    manageHistBtn.SetFont("s10", "Segoe UI")
    manageHistBtn.OnEvent("Click", (*) => ShowHistoryManagerGui())

    ; 🧹 Clear History button (text-based)
    global clearHistBtn := searchGui.Add("Text", "x+15 w40 h30 +Border +Background0x4A1A1A +c0xFF8A80 +Center", "🧹")
    clearHistBtn.SetFont("s10", "Segoe UI")
    clearHistBtn.OnEvent("Click", (*) => ClearSearchHistory())	
	
	    ; 🧩 Show All Matches checkbox
    global showAllMatches := searchGui.Add("CheckBox", "y+-30 x20 w145 h25 +Background0x0B161D +cWhite", "Show All Matches")
    showAllMatches.Value := 0
    global matchMode := showAllMatches.Value
    showAllMatches.OnEvent("Click", (*) => (
        matchMode := showAllMatches.Value,
        SetTimer(DelayedLiveSearch, -1)
    ))

    ; 🌟 Fuzzy Match checkbox
    global fuzzyMatch := searchGui.Add("CheckBox", "x+10 w110 h25 +Background0x0B161D +cWhite", "Fuzzy Match")
    fuzzyMatch.Value := 0
    global useFuzzyMatch := fuzzyMatch.Value
    fuzzyMatch.OnEvent("Click", (*) => (
        useFuzzyMatch := fuzzyMatch.Value,
        SetTimer(DelayedLiveSearch, -1)
    ))

    ; 📍 Context Mode checkbox
    global contextMode := searchGui.Add("CheckBox", "x+10 w150 h25 +Background0x0B161D +cWhite", "Show Full Context")
    contextMode.Value := 0
    global showFullContext := contextMode.Value
    contextMode.OnEvent("Click", (*) => (
        showFullContext := contextMode.Value,
        SetTimer(DelayedLiveSearch, -1)
    ))	

    ; 🏷️ Tooltip mapping
    global ToolTipData
    ToolTipData[searchHelpBtn.Hwnd] := "Open help"
    ToolTipData[exportResultsBtn.Hwnd] := "Export search results"
    ToolTipData[clearHistBtn.Hwnd] := "Clear all search history"
    ToolTipData[manageHistBtn.Hwnd] := "Manage search history"
    ToolTipData[historyDropdown.Hwnd] := "Select from recent searches"
    ToolTipData[searchScope.Hwnd]     := "Select Search area: site, comments, all"
    ToolTipData[showAllMatches.Hwnd]  := "Include all results"
    ToolTipData[fuzzyMatch.Hwnd]      := "Allow partial matches"
    ToolTipData[contextMode.Hwnd]     := "Include surrounding context"

    ; 🔢 Match count label
    global matchLabel := searchGui.Add("Text", "x20 y105 w523 +cWhite", " ")

    ; 🗌 Results
    global resultsViewer := searchGui.Add("ListView", "y+10 w850 h600 -Multi +Background0x1E1E1E +cWhite", ["Page · Tab                     ", "Type                                 ", "Details"])
    resultsViewer.SetFont("s16", "Segoe UI")
    resultsViewer.OnEvent("DoubleClick", ShowResultDetails)
    try DllCall("uxtheme\SetWindowTheme", "Ptr", resultsViewer.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)

    searchGui.OnEvent("Size", SearchExplorer_OnSize)
    searchGui.Show()
    ApplyDarkTitleBar(searchGui.Hwnd)
}

SearchExplorer_OnSize(gui, minMax, w, h) {
    global resultsViewer, matchLabel
    static margin := 20, listTop := 135
    if (minMax = -1)
        return
    listW := w - margin * 2
    listH := h - listTop - margin
    if (listW < 200)
        listW := 200
    if (listH < 100)
        listH := 100
    try {
        resultsViewer.Move(margin, listTop, listW, listH)
        matchLabel.Move(margin, 105, listW)
    }
}

DelayedLiveSearch() {
    global pendingTerm
    pendingTerm := Trim(StrLower(searchField.Value))
    LiveSearch()
}

#HotIf WinActive("Search Explorer")
Esc::WinClose("Search Explorer")
#HotIf

#HotIf WinActive("Search History Manager")
Esc::WinClose("Search History Manager")
#HotIf

ShowHistoryManagerGui() {
    static historyManager := ""
    if IsObject(historyManager) {
        historyManager.Show()
        return
    }

    historyManager := Gui("+Resize", "Search History Manager")
    historyManager.BackColor := "0x0F111A"
    historyManager.MarginX := 20
    historyManager.MarginY := 20
    historyManager.SetFont("s14", "Segoe UI")

    historyManager.Add("Text", "x10 y10 cWhite", "  Select an entry → Right-click to delete it:")

    global historyListBox := historyManager.Add("ListBox", "x20 y+5 w400 h400 +Background0x141B20 +cWhite vHistoryListBox")
    try DllCall("uxtheme\SetWindowTheme", "Ptr", historyListBox.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
    historyListBox.OnEvent("ContextMenu", HistoryListContextMenu)

    ; ✅ New Feature: Double-click loads term into searchField and triggers search
    historyListBox.OnEvent("DoubleClick", (*) => (
        searchField.Value := historyListBox.Text,
        SetTimer(DelayedLiveSearch, -1)
    ))

    RefreshHistoryListBox()
    historyManager.Show()
    ApplyDarkTitleBar(historyManager.Hwnd)
}



; 📜 Utility: Add to History + Save
AddToSearchHistory(term) {
    global searchHistory, historyListBox
    file := "Data\SearchHistory.txt"

    ; Remove duplicates
    Loop searchHistory.Length {
        if (Trim(StrLower(searchHistory[A_Index])) = Trim(StrLower(term))) {
            searchHistory.RemoveAt(A_Index)
            break
        }
    }
    searchHistory.InsertAt(1, term)

    while (searchHistory.Length > 200)
        searchHistory.Pop()

    FileDelete(file)
    for entry in searchHistory
        FileAppend(entry "`n", file)

    RefreshSearchHistoryDropdown()
    if (IsSet(historyListBox) && IsObject(historyListBox))
        RefreshHistoryListBox()
}



; 🔄 Refresh Dropdown with History
RefreshSearchHistoryDropdown() {
    global historyDropdown, searchHistory
    try {
        historyDropdown.Delete()
        historyDropdown.Add(searchHistory)
    }
}



RefreshHistoryListBox() {
    global historyListBox, searchHistory
    if !IsSet(historyListBox) or !IsObject(historyListBox)
        return
    historyListBox.Delete()
    for item in searchHistory
        historyListBox.Add([item])  ; 🧠 must be array
}




DeleteHistoryItem(term) {
    global searchHistory
    file := "Data\SearchHistory.txt"

    newList := []
    for item in searchHistory {
        if (item != term)
            newList.Push(item)
    }
    searchHistory := newList

    try FileDelete(file)
    for item in searchHistory
        FileAppend(item "`n", file)

    RefreshSearchHistoryDropdown()
    RefreshHistoryListBox()
}



; 🧹 Clear History
ClearSearchHistory() {
    global searchHistory, historyDropdown
    searchHistory := []

    file := "Data\SearchHistory.txt"
    try {
        if FileExist(file)
            FileDelete(file)
    }

    RefreshSearchHistoryDropdown()
    RefreshHistoryListBox()
	
	ShowToast("Search history cleared.")
}



ContextDeleteHistoryItem(ctrl, *) {
    global searchHistory
    selected := ctrl.Text
    if (selected = "")
        return
    DeleteHistoryItem(selected)
}



ShowHistoryContextMenu(ctrl, *) {
    selected := ctrl.Text
    if (selected = "")
        return
    menu := Menu()
    label := "❌ Delete '" . selected . "'"
    menu.Add(label, (*) => DeleteHistoryItem(selected))
    menu.Show()
}



HistoryListContextMenu(ctrl, *) {
    selected := ctrl.Text
    if (selected = "")
        return
    ctxMenu := Menu()
    label := "❌ Delete '" selected "'"
    ctxMenu.Add(label, (*) => DeleteHistoryItem(selected))
    ctxMenu.Show()
}



ShowSearchHelp(*) {
    helpGui := Gui("+AlwaysOnTop +ToolWindow", "Search Explorer Help")
    helpGui.BackColor := "0x0F111A"
    helpGui.MarginX := 20
    helpGui.MarginY := 20
    helpGui.SetFont("s14", "Segoe UI")

    text := "
    (
📘 Search Explorer Help Guide

🔍 Purpose:
Instantly search your saved websites and all comment files with exact or fuzzy matching.

🧭 How to Use:
1️⃣ Type your search term in the box
2️⃣ Select scope from dropdown:
    • Site Name/URL
    • Comments
    • Everywhere
3️⃣ Use checkboxes to control:
    • Show Full Context (surrounding text)
    • Show All Matches (every occurrence)
    • Fuzzy Match (tolerates spelling errors)
4️⃣ View results in the lower pane.

🧠 Behavior:
• Fuzzy Match supports minor typos and similar words
• Show Full Context:
    ⤷ On: 250 chars before/after
    ⤷ Off: 500 chars after match
• Show All Matches:
    ⤷ On: Lists every match in every file
    ⤷ Off: Only first match per file

📂 Search Sources:
• websites.ini → site names and URLs (sections: Page 01 - Tab 01 … Page 10 - Tab 10)
• Comments\Tab Comments\Page ## - Tab ##.txt → tab-specific comments
• Comments\Site Comments\Page ## - Tab ## - Site #.txt → site-specific comments

🖱️ Interaction:
• Double-click any result to view its full context in a popup window
    ⤷ Same info shown in main result, but separately focused for clarity
    ⤷ Useful for navigating dense result sets more easily

📌 Notes:
• Empty search box clears results
• Missing comment files are ignored silently
• You can edit any result source manually from the original files

🕒 Performance:
• A tooltip shows how long the search took (in seconds)
    )"

    helpEdit := helpGui.Add("Edit", "w600 h550 +ReadOnly +Multi +Background0x141B20 +cWhite", text)
    try DllCall("uxtheme\SetWindowTheme", "Ptr", helpEdit.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
    helpEdit.OnEvent("Focus", (*) => SendMessage(0x00B1, 0, 0,, helpEdit.Hwnd))

    okBtn := helpGui.Add("Text", "y+10 w80 h30 +Border +Background0x1B2A3A +c0x4FC3F7 +Center", "✔ OK")
    okBtn.SetFont("s12 bold", "Segoe UI")
    okBtn.OnEvent("Click", (*) => helpGui.Destroy())

    helpGui.Show()
    ApplyDarkTitleBar(helpGui.Hwnd)
    SendMessage(0x00B1, 0, 0,, helpEdit.Hwnd)
    SendMessage(0x00B7, 0, 0,, helpEdit.Hwnd)
}



ShowResultDetails(ctrl, info) {
    selectedRow := ctrl.GetNext(0, "F")
    if !selectedRow
        return

    tab     := ctrl.GetText(selectedRow, 1)
    type    := ctrl.GetText(selectedRow, 2)
    details := ctrl.GetText(selectedRow, 3)

    popup := Gui("+AlwaysOnTop +MinSize400x250", "Details for Tab: " tab)
    popup.BackColor := "0x0F111A"
    popup.MarginX := 15
    popup.MarginY := 15
    popup.SetFont("s15", "Segoe UI")

    popup.Add("Text", "w600 cWhite", "🗂 Tab Name:`n" tab)
    popup.Add("Text", "y+10 w400 cWhite", "📌 Match Type:`n" type)

    ; Use read-only Edit control with same styling as comment windows
    detailEdit := popup.Add("Edit", "y+10 w600 h450 +Wrap +VScroll +ReadOnly +cWhite +Background0x202020", details)
    try DllCall("uxtheme\SetWindowTheme", "Ptr", detailEdit.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)
    detailEdit.OnEvent("Focus", (*) => SendMessage(0x00B1, 0, 0,, detailEdit.Hwnd))

    closeBtn := popup.Add("Text", "y+15 w80 h28 +Border +Background0x2C2C2C +c0xE0E0E0 +Center", "Close")
    closeBtn.SetFont("s10", "Segoe UI")
    closeBtn.OnEvent("Click", (*) => popup.Destroy())
    Hotkey("Esc", (*) => popup.Destroy(), "On")

    popup.Show("AutoSize Center")
    ApplyDarkTitleBar(popup.Hwnd)
    SendMessage(0x00B1, 0, 0,, detailEdit.Hwnd)
    SendMessage(0x00B7, 0, 0,, detailEdit.Hwnd)
}



; ✅ RegExMatchAll Helper
RegExMatchAll(text, pattern) {
    matches := []
    pos := 1
    while RegExMatch(text, pattern, &match, pos) {
        matches.Push({word: match[0], pos: match.Pos})
        pos := match.Pos + StrLen(match[0])
    }
    return matches
}



; ✅ Levenshtein Distance Calculator
Levenshtein(s, t) {
    m := StrLen(s), n := StrLen(t)
    if (m = 0)
        return n
    if (n = 0)
        return m

    matrix := []
    Loop m + 1 {
        row := []
        Loop n + 1
            row.Push(0)
        matrix.Push(row)
    }

    Loop m + 1
        matrix[A_Index][1] := A_Index - 1
    Loop n + 1
        matrix[1][A_Index] := A_Index - 1

    Loop m {
        i := A_Index
        Loop n {
            j := A_Index
            cost := (SubStr(s, i, 1) = SubStr(t, j, 1)) ? 0 : 1
            matrix[i + 1][j + 1] := Min(
                matrix[i][j + 1] + 1,
                matrix[i + 1][j] + 1,
                matrix[i][j] + cost
            )
        }
    }

    return matrix[m + 1][n + 1]
}



; ✅ Final Fuzzy Snippet Generator
FuzzySnippet(text, words, maxDistance := 2, showContext := false, matchMode := false, fallbackPattern := "") {
    snippets := []
    positionsSeen := Map()
    normalizedTokens := []
    matches := RegExMatchAll(text, "\b[\w']+\b")

    for token in matches {
        clean := RegExReplace(token.word, "[^\w]", "")
        normalizedTokens.Push({word: clean, pos: token.pos})
    }

    for token in normalizedTokens {
        for word in words {
            normWord := RegExReplace(word, "[^\w]", "")
            if (Abs(StrLen(token.word) - StrLen(normWord)) > maxDistance)
                continue
            if InStr(token.word, normWord) || InStr(normWord, token.word) || Levenshtein(token.word, normWord) <= maxDistance {
                matchPos := token.pos
                startPos := showContext ? Max(1, matchPos - 250) : matchPos
                snippet := SubStr(text, startPos, 500) . "..."
                if !matchMode
                    return snippet
                if !positionsSeen.Has(matchPos) {
                    snippets.Push(snippet)
                    positionsSeen[matchPos] := true
                }
                break
            }
        }
    }

    ; ✅ Fallback exact match if fuzzy found nothing
    if (snippets.Length = 0 && fallbackPattern != "") {
        pos := 1
        while RegExMatch(text, fallbackPattern, &match, pos) {
            matchPos := match.Pos
            startPos := showContext ? Max(1, matchPos - 250) : matchPos
            snippet := SubStr(text, startPos, 500) . "..."
            if !matchMode
                return snippet
            if !positionsSeen.Has(matchPos) {
                snippets.Push(snippet)
                positionsSeen[matchPos] := true
            }
            pos := match.Pos + StrLen(match[0])
        }
    }

    return matchMode ? snippets : (snippets.Length ? snippets[1] : "")
}



; ✅ URL Splitter (supports malformed domains)
SplitFuzzyTerm(term, &leftTerm, &rightTerm) {
    cleaned := RegExReplace(term, "https?://|www\.", "")
    dotPos := InStr(cleaned, ".")
    if (dotPos > 0) {
        leftTerm := SubStr(cleaned, 1, dotPos - 1)
        rightTerm := SubStr(cleaned, dotPos + 1)
    } else {
        leftTerm := cleaned
        rightTerm := ""
    }
}



; ✅ MatchLogic_URL — fuzzy match domains like flecr.con
MatchLogic_URL(text, leftTerm, rightTerm, maxDistance, &matchPos := 1) {
    domainPattern := "(?i)\b(?:https?://)?(?:www\.)?([\w.-]+\.[a-z]{2,})(?:/\S*)?"
    pos := 1
    while RegExMatch(text, domainPattern, &match, pos) {
        domain := match[1]
        pos := match.Pos + StrLen(match[0])

        dotPos := InStr(domain, ".")
        if (dotPos > 1) {
            left := SubStr(domain, 1, dotPos - 1)
            right := SubStr(domain, dotPos + 1)

            if (Levenshtein(left, leftTerm) <= maxDistance && Levenshtein(right, rightTerm) <= maxDistance) {
                matchPos := InStr(text, domain)
                return matchPos
            }
        }
    }
    return 0
}



; ✅ LiveSearch Function + 🔁 Search History
LiveSearch(*) {
    global searchField, searchScope, matchLabel, resultsViewer, matchMode, tabNames, useFuzzyMatch
    global contextMode, gResults := [], pendingTerm

    local term := Trim(StrLower(searchField.Value))
    local scope := searchScope.Text
    local isFuzzy := useFuzzyMatch
    local maxDistance := 1
    local showFullContext := contextMode.Value

    local searchStart := A_TickCount
    matchLabel.Text := "Searching..."
    if (term = "") {
        matchLabel.Text := "🔎 Type to begin searching..."
        resultsViewer.Delete()
        return
    }

    if !IsObject(tabNames) || tabNames.Length = 0 {
        ShowToast("⚠️ Tab names not initialized.")
        matchLabel.Text := "⚠️ No tabs loaded to search."
        return
    }

    searchWords := isFuzzy ? StrSplit(RegExReplace(term, "'s$", ""), " ") : []
    fallbackPattern := "i)\Q" term "\E"

    ; ✅ Save search term (auto)
    pendingTerm := term
    SetTimer(() => SaveSearchTerm(term), -500)

    ; 🔍 Site Name/URL
    if (scope = "Site Name/URL" || scope = "Everywhere") {
        for tabName, sites in tabSites {
            for site in sites {
                name := StrLower(site.name)
                url := StrLower(site.url)
                matchFound := false

                if isFuzzy {
                    tokens := []
                    for w in RegExMatchAll(name, "\b[\w']+\b")
                        tokens.Push(RegExReplace(w.word, "'s$", ""))
                    matched := 0
                    for sw in searchWords {
                        for token in tokens {
                            if Levenshtein(sw, token) <= maxDistance {
                                matched++
                                break
                            }
                        }
                    }
                    if (matched = searchWords.Length)
                        matchFound := true
                    if (!matchFound) {
                        SplitFuzzyTerm(term, &leftTerm, &rightTerm)
                        if MatchLogic_URL(url, leftTerm, rightTerm, maxDistance)
                            matchFound := true
                    }
                } else {
                    matchFound := RegExMatch(name, fallbackPattern) || RegExMatch(url, fallbackPattern)
                }

                if matchFound {
                    gResults.Push({
                        tab: GetTabDisplayLabelFromLogicalName(tabName),
                        type: "Name/URL",
                        detail: site.name " | " site.url
                    })
                }
            }
        }
    }

    ; 🔍 Tab Comments
    if (scope = "Comments" || scope = "Everywhere") {
        Loop tabNames.Length {
            tab := tabNames[A_Index]
            displayTab := GetTabDisplayLabelFromIndex(A_Index)
            file := ResolveTabCommentPath(tab)
            if !FileExist(file)
                continue
            text := StrLower(FileRead(file, "UTF-8"))

            if isFuzzy {
                SplitFuzzyTerm(term, &leftTerm, &rightTerm)
                matchPos := MatchLogic_URL(text, leftTerm, rightTerm, maxDistance)
                urlSnippet := ""
                if matchPos > 0 {
                    startPos := showFullContext ? Max(1, matchPos - 250) : matchPos
                    urlSnippet := SubStr(text, startPos, 500) . "..."
                }

                snippets := FuzzySnippet(text, searchWords, maxDistance, showFullContext, matchMode, fallbackPattern)

                if IsObject(snippets) {
                    for snippet in snippets {
                        gResults.Push({
                            tab: displayTab,
                            type: "Tab Comment",
                            detail: snippet
                        })
                    }
                } else if (snippets != "") {
                    gResults.Push({
                        tab: displayTab,
                        type: "Tab Comment",
                        detail: snippets
                    })
                }

                ; ✅ Always add URL match if found (even with showAllMatches ON)
                if (urlSnippet != "")
                    gResults.Push({
                        tab: displayTab,
                        type: "Tab Comment",
                        detail: urlSnippet
                    })
            } else {
                pos := 1, matchCount := 0
                while RegExMatch(text, fallbackPattern, &match, pos) {
                    if (!matchMode && matchCount > 0)
                        break
                    snippet := showFullContext
                        ? SubStr(text, Max(1, match.Pos - 250), 500) . "..."
                        : SubStr(text, match.Pos, 500) . "..."
                    gResults.Push({
                        tab: displayTab,
                        type: "Tab Comment",
                        detail: snippet
                    })
                    pos := match.Pos + StrLen(match[0])
                    matchCount++
                }
            }
        }
    }

    ; 📝 Site Comments
    if (scope = "Comments" || scope = "Everywhere") {
        Loop tabNames.Length {
            tab := tabNames[A_Index]
            displayTab := GetTabDisplayLabelFromIndex(A_Index)
            Loop 10 {
                idx := A_Index
                file := ResolveSiteCommentPath(tab, idx)
                if !FileExist(file)
                    continue
                text := StrLower(FileRead(file, "UTF-8"))

                if isFuzzy {
                    SplitFuzzyTerm(term, &leftTerm, &rightTerm)
                    matchPos := MatchLogic_URL(text, leftTerm, rightTerm, maxDistance)
                    urlSnippet := ""
                    if matchPos > 0 {
                        startPos := showFullContext ? Max(1, matchPos - 250) : matchPos
                        urlSnippet := SubStr(text, startPos, 500) . "..."
                    }

                    snippets := FuzzySnippet(text, searchWords, maxDistance, showFullContext, matchMode, fallbackPattern)

                    if IsObject(snippets) {
                        for snippet in snippets {
                            gResults.Push({
                                tab: displayTab,
                                type: "Site" idx " Comment",
                                detail: snippet
                            })
                        }
                    } else if (snippets != "") {
                        gResults.Push({
                            tab: displayTab,
                            type: "Site" idx " Comment",
                            detail: snippets
                        })
                    }

                    ; ✅ Always add URL fallback match too
                    if (urlSnippet != "")
                        gResults.Push({
                            tab: displayTab,
                            type: "Site" idx " Comment",
                            detail: urlSnippet
                        })
                } else {
                    pos := 1, matchCount := 0
                    while RegExMatch(text, fallbackPattern, &match, pos) {
                        if (!matchMode && matchCount > 0)
                            break
                        snippet := showFullContext
                            ? SubStr(text, Max(1, match.Pos - 250), 500) . "..."
                            : SubStr(text, match.Pos, 500) . "..."
                        gResults.Push({
                            tab: displayTab,
                            type: "Site" idx " Comment",
                            detail: snippet
                        })
                        pos := match.Pos + StrLen(match[0])
                        matchCount++
                    }
                }
            }
        }
    }

    ; 🎯 Display Results
    resultsViewer.Delete()
    for result in gResults {
        resultsViewer.Add("", result.tab, result.type, result.detail)
    }

    elapsed := (A_TickCount - searchStart) / 1000
    matchLabel.Text := "🔎 " gResults.Length " matches found (scope: " scope ")"
    ToolTip "🔍 Search completed in " Round(elapsed, 2) "s"
    SetTimer(() => ToolTip(), -3000)
}



SaveSearchTerm(term) {
    global pendingTerm, searchField, searchHistory, lastSavedTerm
    global historyListBox  ; Ensure ListBox also refreshes live

    current := Trim(StrLower(searchField.Value))
    if (term != pendingTerm || current != term)
        return

    ; 🧠 Filter junk terms (keep URLs, phrases, useful single words)
    if (StrLen(term) < 4 && !InStr(term, ".") && !InStr(term, "/")) {
        if !RegExMatch(term, "[aeiou]")  ; likely garbage
            return
    }

    ; ✅ Add to history only if not already saved
    file := "Data\SearchHistory.txt"
    if !FileExist(file)
        FileAppend("", file)

    existing := StrSplit(FileRead(file), "`n")
    filtered := []
    for line in existing {
        cleaned := Trim(StrLower(line))
        if (cleaned != term && cleaned != "")
            filtered.Push(cleaned)
    }

    ; Insert at top
    filtered.InsertAt(1, term)
    while (filtered.Length > 200)
        filtered.Pop()

    ; Save back to file
    FileDelete(file)
    for entry in filtered
        FileAppend(entry "`n", file)

    ; 🔄 Update globals and UI
    searchHistory := filtered.Clone()
    RefreshSearchHistoryDropdown()
    if (IsSet(historyListBox) && IsObject(historyListBox))
        RefreshHistoryListBox()

    pendingTerm := ""
    lastSavedTerm := term
}



ExportSearchResults(*) {
    global resultsViewer

    ; Row count check
    rowCount := resultsViewer.GetCount()
    if (rowCount < 1) {
        MsgBox("⚠️ No search results to export.")
        return
    }

    ; Build tab-separated output
    output := "Tab`tType`tDetails`r`n"
    Loop rowCount {
        i := A_Index
        tab := resultsViewer.GetText(i, 1)
        type := resultsViewer.GetText(i, 2)
        detail := resultsViewer.GetText(i, 3)
        output .= tab "`t" type "`t" detail "`r`n"
    }

    ; File save prompt
    path := FileSelect("S", "", "Save Search Results", "Text Documents (*.txt)")
    if (path = "")
        return

    ; Save content
    FileAppend(output, path)
    MsgBox("✅ Search results saved to:`n" path)
}



; ═══════════════════════════════════════════════════════════════════════════════
; 📌 INTEGRATED SEARCH PANEL — Docked to left side of Main GUI
; ═══════════════════════════════════════════════════════════════════════════════

global searchPanelGui := ""
global searchPanelVisible := false
global panelSearchField := ""
global panelResultsViewer := ""
global panelMatchLabel := ""
global panelSearchScope := ""
global panelHistoryDD := ""
global panelMatchMode := 0
global panelUseFuzzyMatch := 0
global panelShowFullContext := 0
global panelPendingTerm := ""
global panelGResults := []
global PANEL_WIDTH := 420

; ☰ Toggle search panel open/close
ToggleSearchPanel(*) {
    global searchPanelVisible
    if searchPanelVisible
        HideSearchPanel()
    else
        ShowSearchPanel()
}

; 📌 Create and show the integrated search panel
ShowSearchPanel(*) {
    global searchPanelGui, searchPanelVisible, myGui, panelToggleBtn
    global panelSearchField, panelResultsViewer, panelMatchLabel
    global panelSearchScope, panelHistoryDD
    global panelMatchMode, panelUseFuzzyMatch, panelShowFullContext
    global panelPendingTerm, PANEL_WIDTH, searchHistory

    if searchPanelVisible
        return

    panelW := PANEL_WIDTH

    ; Get main GUI position and size
    myGui.GetPos(&gx, &gy, &gw, &gh)

    ; If main GUI is too close to left edge, nudge it right
    if (gx < panelW + 5) {
        newGx := panelW + 10
        myGui.Move(newGx, gy)
        gx := newGx
    }

    if IsObject(searchPanelGui) {
        ; Panel already created — just re-show
        searchPanelGui.Show("x" (gx - panelW) " y" gy " w" panelW " h" gh " NoActivate")
        searchPanelVisible := true
        panelToggleBtn.Text := "⏴"
        return
    }

    ; --- Create panel GUI (owned by main GUI, no caption, same background) ---
    searchPanelGui := Gui("+Owner" myGui.Hwnd " -Caption +ToolWindow", "")
    searchPanelGui.BackColor := "0x0B161D"
    searchPanelGui.MarginX := 10
    searchPanelGui.MarginY := 10

    cw := panelW - 24  ; usable content width

    ; 🔍 Panel header
    searchPanelGui.SetFont("s12 bold", "Segoe UI")
    searchPanelGui.Add("Text", "x10 y8 w" cw " h25 +Center +c0x4FC3F7 +BackgroundTrans", "🔍 Search Explorer")

    ; 🔎 Search field
    searchPanelGui.SetFont("s11 norm", "Segoe UI")
    panelSearchField := searchPanelGui.Add("Edit", "x10 y38 w" cw " h28 +Background0x1E1E1E +cWhite")
    panelSearchField.OnEvent("Change", (*) => SetTimer(PanelDelayedLiveSearch, -150))
    try DllCall("uxtheme\SetWindowTheme", "Ptr", panelSearchField.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)

    ; 🕽️ Scope dropdown
    panelSearchScope := searchPanelGui.Add("DropDownList", "x10 y+5 w" (cw // 2 - 2) " +cWhite Background0x1A1F2B", ["Site Name/URL", "Comments", "Everywhere"])
    panelSearchScope.Choose(1)
    panelSearchScope.OnEvent("Change", (*) => SetTimer(PanelDelayedLiveSearch, -1))

    ; 🔄 History dropdown
    panelHistoryDD := searchPanelGui.Add("DropDownList", "x+" 4 " w" (cw // 2 - 2) " r10 +cWhite Background0x1A1F2B")
    PanelRefreshHistoryDD()
    panelHistoryDD.OnEvent("Change", (*) => (
        panelSearchField.Value := panelHistoryDD.Text,
        SetTimer(PanelDelayedLiveSearch, -1)
    ))

    ; ✅ Checkboxes row
    searchPanelGui.SetFont("s9 norm", "Segoe UI")
    pnlChkAll := searchPanelGui.Add("CheckBox", "x10 y+8 w125 h20 +Background0x0B161D +cWhite", "Show All Matches")
    pnlChkAll.Value := 0
    pnlChkAll.OnEvent("Click", (*) => (panelMatchMode := pnlChkAll.Value, SetTimer(PanelDelayedLiveSearch, -1)))

    pnlChkFuzzy := searchPanelGui.Add("CheckBox", "x+5 w100 h20 +Background0x0B161D +cWhite", "Fuzzy Match")
    pnlChkFuzzy.Value := 0
    pnlChkFuzzy.OnEvent("Click", (*) => (panelUseFuzzyMatch := pnlChkFuzzy.Value, SetTimer(PanelDelayedLiveSearch, -1)))

    pnlChkCtx := searchPanelGui.Add("CheckBox", "x+5 w130 h20 +Background0x0B161D +cWhite", "Show Full Context")
    pnlChkCtx.Value := 0
    pnlChkCtx.OnEvent("Click", (*) => (panelShowFullContext := pnlChkCtx.Value, SetTimer(PanelDelayedLiveSearch, -1)))

    ; 🔢 Match count
    searchPanelGui.SetFont("s10 norm", "Segoe UI")
    panelMatchLabel := searchPanelGui.Add("Text", "x10 y+6 w" cw " h20 +cWhite", "🔎 Type to begin searching...")

    ; 📋 Results ListView
    panelResultsViewer := searchPanelGui.Add("ListView", "x10 y+5 w" cw " h400 -Multi +Background0x1E1E1E +cWhite", ["Page · Tab", "Type", "Details"])
    panelResultsViewer.SetFont("s10", "Segoe UI")
    panelResultsViewer.OnEvent("DoubleClick", PanelResultNavigate)
    try DllCall("uxtheme\SetWindowTheme", "Ptr", panelResultsViewer.Hwnd, "Str", "DarkMode_Explorer", "Ptr", 0)

    ; Handle resize
    searchPanelGui.OnEvent("Size", PanelOnSize)
    searchPanelGui.OnEvent("Close", (*) => HideSearchPanel())

    ; Show panel docked to left of main GUI
    searchPanelGui.Show("x" (gx - panelW) " y" gy " w" panelW " h" gh " NoActivate")
    searchPanelVisible := true
    panelToggleBtn.Text := "⏴"
}

; 📌 Hide the search panel
HideSearchPanel(*) {
    global searchPanelGui, searchPanelVisible, panelToggleBtn
    if (!searchPanelVisible || !IsObject(searchPanelGui))
        return
    try searchPanelGui.Hide()
    searchPanelVisible := false
    panelToggleBtn.Text := "☰"
}

; 📌 Keep panel docked to left side of main GUI
SyncPanelPosition() {
    global myGui, searchPanelGui, PANEL_WIDTH
    try {
        myGui.GetPos(&gx, &gy, &gw, &gh)
        searchPanelGui.Move(gx - PANEL_WIDTH, gy, PANEL_WIDTH, gh)
    }
}

; 📌 Handle panel resize (adjust ListView height)
PanelOnSize(gui, minMax, w, h) {
    global panelResultsViewer, panelMatchLabel
    if (minMax = -1)
        return
    static listTop := 175
    listW := w - 20
    listH := h - listTop - 10
    if (listW < 100)
        listW := 100
    if (listH < 50)
        listH := 50
    try {
        panelResultsViewer.Move(10, listTop, listW, listH)
        panelMatchLabel.Move(10, , listW)
    }
}

; 📌 Refresh panel history dropdown
PanelRefreshHistoryDD() {
    global panelHistoryDD, searchHistory
    try {
        panelHistoryDD.Delete()
        panelHistoryDD.Add(searchHistory)
    }
}

; 📌 Delayed search trigger for panel
PanelDelayedLiveSearch() {
    global panelPendingTerm, panelSearchField
    panelPendingTerm := Trim(StrLower(panelSearchField.Value))
    PanelLiveSearch()
}

; 📌 Panel live search (uses same data as main Search Explorer)
PanelLiveSearch(*) {
    global panelSearchField, panelSearchScope, panelMatchLabel, panelResultsViewer
    global panelMatchMode, panelUseFuzzyMatch, panelShowFullContext
    global panelGResults, panelPendingTerm, tabSites, tabNames

    panelGResults := []
    local term := Trim(StrLower(panelSearchField.Value))
    local scope := panelSearchScope.Text
    local isFuzzy := panelUseFuzzyMatch
    local maxDistance := 1
    local showCtx := panelShowFullContext
    local mMode := panelMatchMode

    local searchStart := A_TickCount
    panelMatchLabel.Text := "Searching..."

    if (term = "") {
        panelMatchLabel.Text := "🔎 Type to begin searching..."
        panelResultsViewer.Delete()
        return
    }

    if !IsObject(tabNames) || tabNames.Length = 0 {
        panelMatchLabel.Text := "⚠️ No tabs loaded to search."
        return
    }

    searchWords := isFuzzy ? StrSplit(RegExReplace(term, "'s$", ""), " ") : []
    fallbackPattern := "i)\Q" term "\E"

    ; Save search term (auto)
    panelPendingTerm := term
    SetTimer(() => PanelSaveSearchTerm(term), -500)

    ; 🔍 Site Name/URL
    if (scope = "Site Name/URL" || scope = "Everywhere") {
        for tabName, sites in tabSites {
            for site in sites {
                name := StrLower(site.name)
                url := StrLower(site.url)
                matchFound := false

                if isFuzzy {
                    tokens := []
                    for w in RegExMatchAll(name, "\b[\w']+\b")
                        tokens.Push(RegExReplace(w.word, "'s$", ""))
                    matched := 0
                    for sw in searchWords {
                        for token in tokens {
                            if Levenshtein(sw, token) <= maxDistance {
                                matched++
                                break
                            }
                        }
                    }
                    if (matched = searchWords.Length)
                        matchFound := true
                    if (!matchFound) {
                        SplitFuzzyTerm(term, &leftTerm, &rightTerm)
                        if MatchLogic_URL(url, leftTerm, rightTerm, maxDistance)
                            matchFound := true
                    }
                } else {
                    matchFound := RegExMatch(name, fallbackPattern) || RegExMatch(url, fallbackPattern)
                }

                if matchFound {
                    panelGResults.Push({
                        tab: GetTabDisplayLabelFromLogicalName(tabName),
                        type: "Name/URL",
                        detail: site.name " | " site.url
                    })
                }
            }
        }
    }

    ; 🔍 Tab Comments
    if (scope = "Comments" || scope = "Everywhere") {
        Loop tabNames.Length {
            tab := tabNames[A_Index]
            displayTab := GetTabDisplayLabelFromIndex(A_Index)
            file := ResolveTabCommentPath(tab)
            if !FileExist(file)
                continue
            text := StrLower(FileRead(file, "UTF-8"))

            if isFuzzy {
                SplitFuzzyTerm(term, &leftTerm, &rightTerm)
                matchPos := MatchLogic_URL(text, leftTerm, rightTerm, maxDistance)
                urlSnippet := ""
                if matchPos > 0 {
                    startPos := showCtx ? Max(1, matchPos - 250) : matchPos
                    urlSnippet := SubStr(text, startPos, 500) . "..."
                }
                snippets := FuzzySnippet(text, searchWords, maxDistance, showCtx, mMode, fallbackPattern)
                if IsObject(snippets) {
                    for snippet in snippets
                        panelGResults.Push({ tab: displayTab, type: "Tab Comment", detail: snippet })
                } else if (snippets != "") {
                    panelGResults.Push({ tab: displayTab, type: "Tab Comment", detail: snippets })
                }
                if (urlSnippet != "")
                    panelGResults.Push({ tab: displayTab, type: "Tab Comment", detail: urlSnippet })
            } else {
                pos := 1, matchCount := 0
                while RegExMatch(text, fallbackPattern, &match, pos) {
                    if (!mMode && matchCount > 0)
                        break
                    snippet := showCtx
                        ? SubStr(text, Max(1, match.Pos - 250), 500) . "..."
                        : SubStr(text, match.Pos, 500) . "..."
                    panelGResults.Push({ tab: displayTab, type: "Tab Comment", detail: snippet })
                    pos := match.Pos + StrLen(match[0])
                    matchCount++
                }
            }
        }
    }

    ; 📝 Site Comments
    if (scope = "Comments" || scope = "Everywhere") {
        Loop tabNames.Length {
            tab := tabNames[A_Index]
            displayTab := GetTabDisplayLabelFromIndex(A_Index)
            Loop 10 {
                idx := A_Index
                file := ResolveSiteCommentPath(tab, idx)
                if !FileExist(file)
                    continue
                text := StrLower(FileRead(file, "UTF-8"))

                if isFuzzy {
                    SplitFuzzyTerm(term, &leftTerm, &rightTerm)
                    matchPos := MatchLogic_URL(text, leftTerm, rightTerm, maxDistance)
                    urlSnippet := ""
                    if matchPos > 0 {
                        startPos := showCtx ? Max(1, matchPos - 250) : matchPos
                        urlSnippet := SubStr(text, startPos, 500) . "..."
                    }
                    snippets := FuzzySnippet(text, searchWords, maxDistance, showCtx, mMode, fallbackPattern)
                    if IsObject(snippets) {
                        for snippet in snippets
                            panelGResults.Push({ tab: displayTab, type: "Site" idx " Comment", detail: snippet })
                    } else if (snippets != "") {
                        panelGResults.Push({ tab: displayTab, type: "Site" idx " Comment", detail: snippets })
                    }
                    if (urlSnippet != "")
                        panelGResults.Push({ tab: displayTab, type: "Site" idx " Comment", detail: urlSnippet })
                } else {
                    pos := 1, matchCount := 0
                    while RegExMatch(text, fallbackPattern, &match, pos) {
                        if (!mMode && matchCount > 0)
                            break
                        snippet := showCtx
                            ? SubStr(text, Max(1, match.Pos - 250), 500) . "..."
                            : SubStr(text, match.Pos, 500) . "..."
                        panelGResults.Push({ tab: displayTab, type: "Site" idx " Comment", detail: snippet })
                        pos := match.Pos + StrLen(match[0])
                        matchCount++
                    }
                }
            }
        }
    }

    ; 🎯 Display Results in panel
    panelResultsViewer.Delete()
    for result in panelGResults
        panelResultsViewer.Add("", result.tab, result.type, result.detail)

    elapsed := (A_TickCount - searchStart) / 1000
    panelMatchLabel.Text := "🔎 " panelGResults.Length " matches found (scope: " scope ")"
    ToolTip "🔍 Panel search completed in " Round(elapsed, 2) "s"
    SetTimer(() => ToolTip(), -3000)
}

; 📌 Panel save search term
PanelSaveSearchTerm(term) {
    global panelPendingTerm, panelSearchField, searchHistory, lastSavedTerm

    current := Trim(StrLower(panelSearchField.Value))
    if (term != panelPendingTerm || current != term)
        return

    ; Filter junk terms
    if (StrLen(term) < 4 && !InStr(term, ".") && !InStr(term, "/")) {
        if !RegExMatch(term, "[aeiou]")
            return
    }

    file := "Data\SearchHistory.txt"
    if !FileExist("Data")
        DirCreate("Data")
    if !FileExist(file)
        FileAppend("", file)

    existing := StrSplit(FileRead(file), "`n")
    filtered := []
    for line in existing {
        cleaned := Trim(StrLower(line))
        if (cleaned != term && cleaned != "")
            filtered.Push(cleaned)
    }
    filtered.InsertAt(1, term)
    while (filtered.Length > 200)
        filtered.Pop()

    FileDelete(file)
    for entry in filtered
        FileAppend(entry "`n", file)

    searchHistory := filtered.Clone()
    RefreshSearchHistoryDropdown()
    PanelRefreshHistoryDD()
    if (IsSet(historyListBox) && IsObject(historyListBox))
        RefreshHistoryListBox()

    panelPendingTerm := ""
    lastSavedTerm := term
}

; 📌 Navigate to page/tab when double-clicking a panel result
PanelResultNavigate(ctrl, info) {
    selectedRow := ctrl.GetNext(0, "F")
    if !selectedRow
        return

    tabLabel := ctrl.GetText(selectedRow, 1)

    ; Parse "Page XX - Tab YY" format
    if RegExMatch(tabLabel, "i)Page\s+(\d+)\s*[-–]\s*Tab\s+(\d+)", &m) {
        pageNum := Integer(m[1])
        localTab := Integer(m[2])

        ; Navigate main GUI to the correct page and tab
        LauncherSwitchPage(pageNum)
        LauncherSwitchTab(localTab)
    }
}

