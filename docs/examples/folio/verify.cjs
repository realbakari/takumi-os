const assert = require('node:assert/strict')
const fs = require('node:fs')
const bible = require('../../../default/kata/folio/Bible.js')

const books = JSON.parse(fs.readFileSync(process.argv[2] || __dirname + '/../../../default/kata/folio/bible.json', 'utf8'))
assert.equal(bible.validateBooks(books), '')
assert.equal(books.length, 66)
assert.ok(bible.validateBooks([{name: 'Genesis', chapters: [[]]}]))
assert.ok(bible.validateBooks([{name: 'Genesis', chapters: [[null]]}]))
const index = bible.buildIndex(books)
assert.equal(index.text.length, 31102)
const find = q => bible.search(books, index, q, 50)
let chapters = 0
let total = 0
for (const [b, book] of books.entries()) {
    for (const [c, verses] of book.chapters.entries()) {
        chapters++
        for (const [v, line] of verses.entries()) {
            const label = bible.formatReference(books, b, c, v)
            const result = find(label)
            assert.deepEqual(result.jump, {book: b, chapter: c, verse: v, highlight: true}, label)
            assert.equal(result.results[0].text, line)
            total++
        }
    }
}
assert.equal(chapters, 1189)
assert.equal(total, 31102)
assert.match(find('1 John 4:8').results[0].text, /God is love/)
assert.equal(find('John 3:16-18').results.length, 3)
for (const q of ['John 0', 'John 3:0', 'John 3:36-37', 'John 3:5-4', 'John 22:1']) {
    assert.equal(find(q).kind, 'invalid', q)
}
assert.equal(find('noSuchVerseHere').kind, 'none')
assert.equal(find('God so loved the world').results[0].label, 'John 3:16')
assert.equal(bible.neighborChapter(books, 0, 0, -1), null)
assert.equal(bible.neighborChapter(books, 65, 21, 1), null)
assert.deepEqual(bible.neighborChapter(books, 0, 49, 1), {book: 1, chapter: 0})
console.log(books.length, 'books,', chapters, 'chapters,', total, 'verse lookups verified')
assert.deepEqual(bible.savedPlaces('["61:3:7","61:3:7","0:0:999","01:0:0"]', books), ['61:3:7'])
assert.deepEqual(bible.savedPlaces('bad data', books), [])
