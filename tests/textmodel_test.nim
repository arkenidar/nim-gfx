# tests/textmodel_test.nim — headless tests for ui/textmodel (pure text editing).
import ui/textmodel

var m = TextModel()

# append
m.insert("abc")
doAssert m.text == "abc" and m.cursor == 3, "append"

# insert at middle
m.moveHome()
m.moveRight()
m.insert("X")
doAssert m.text == "aXbc" and m.cursor == 2, "insert middle"

# selection replace-all
m.selectAll()
m.insert("hi")
doAssert m.text == "hi" and m.cursor == 2, "replace all"

# deleteBackward (char before cursor)
m.deleteBackward()
doAssert m.text == "h" and m.cursor == 1, "deleteBackward"

# deleteBackward with selection
m = TextModel()
m.insert("abcd")
m.anchor = 0
m.cursor = 2
doAssert m.hasSelection, "hasSelection"
m.deleteBackward()
doAssert m.text == "cd" and m.cursor == 0, "deleteBackward selection"

# UTF-8 movement
m = TextModel()
m.insert("aé")
doAssert m.text.len == 3, "utf8 byte len"
m.moveLeft()
doAssert m.cursor == 1, "utf8 moveLeft"
m.moveRight()
doAssert m.cursor == 3, "utf8 moveRight"

# maxLen truncation
m = TextModel(maxLen: 3)
m.insert("abcde")
doAssert m.text == "abc", "maxLen"

# uppercase
m = TextModel(uppercase: true)
m.insert("ab")
doAssert m.text == "AB", "uppercase"

# selectAll + deleteForward
m = TextModel()
m.insert("xyz")
m.selectAll()
m.deleteForward()
doAssert m.text == "" and m.cursor == 0, "selectAll deleteForward"

# grapheme-cluster-aware movement (UAX #29)

# combining mark: "e" + U+0301 = one grapheme (3 bytes)
m = TextModel()
m.insert("e\u{301}")
doAssert m.text.len == 3, "combining byte len"
m.moveLeft()
doAssert m.cursor == 0, "combining moveLeft (skips both code points)"
m.moveRight()
doAssert m.cursor == 3, "combining moveRight"
m.deleteBackward()
doAssert m.text == "" and m.cursor == 0, "combining deleteBackward deletes one grapheme"

# regional-indicator pair (flag) = one grapheme
m = TextModel()
m.insert("\u{1F1FA}\u{1F1F8}")
doAssert m.text.len == 8, "flag byte len"
m.moveLeft()
doAssert m.cursor == 0, "flag moveLeft (skips both RIs)"

# ZWJ emoji sequence = one grapheme
m = TextModel()
m.insert("\u{1F468}\u{200D}\u{1F469}")
m.moveLeft()
doAssert m.cursor == 0, "zwj moveLeft (skips the whole sequence)"

# clear() resets text + cursor + selection but keeps maxLen/uppercase
m = TextModel(maxLen: 5, uppercase: true)
m.insert("abc")
m.clear()
doAssert m.text == "" and m.cursor == 0 and m.anchor == 0, "clear"
doAssert m.maxLen == 5 and m.uppercase == true, "clear keeps transforms"
m.insert("xy")
doAssert m.text == "XY", "clear then insert still honors uppercase"

echo "textmodel tests OK"
