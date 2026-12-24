<!-- Written by ./test/kata --write from lib/kata.sh. Change a message there, then run it. -->
# What takumi kata check says

With `--json`, `errors` holds `{line, column, endColumn, source, code, message, fix, put}` for each; `put` is the line written right, when there is
only one way. The codes stay the same from one Takumi to the next.

| Code | Says | What to do |
|---|---|---|
| `asks` | “…” has something to ask you as it runs | Run it yourself, outside the kata |
| `bad-keep` | Kata cannot do “…” | Choose from: add 1 to water, take 1 from water, set water to 0, add "Milk" to shopping, clear shopping, clear ticked shopping |
| `bad-progress` | “…” does not say how far there is to go | Write it like this: progress water of 8 |
| `bad-remember` | An app remembers a number, words or a list, by a name of one word | Write it like this: remember water as 0, remember name as "Ada", remember tasks as a list |
| `bad-value` | “brightness” cannot take “…” | It takes a number from 1 to 100, such as: brightness 40 |
| `bad-word` | “…” cannot be a word | Write it like this: to dim to {level} |
| `calls-itself` | “…” uses itself, so it would never end | Take the line that leads back to it out |
| `empty-block` | Nothing is written under “…” | Write its lines below it, two spaces further in |
| `indent` | The lines under “…” cannot belong to it | Start them as far in as the line above |
| `misplaced` | “…” does not belong here | Steps and limits go under the plan or app, two spaces in; words of your own start at the edge |
| `never-touch` | “Turn Wi-Fi off” changes Wi-Fi, which this kata promises never to touch | Take that line out |
| `newer` | This was written for a newer Kata | Update Takumi, then open it again |
| `no-into` | “…” does not say where what is typed goes | Write it like this: field "…" into tasks |
| `no-limits` | It does not say what it may change | Add a line under its name: may change wifi |
| `no-loops` | A kata does not repeat, so that it always ends | Write the step once for each time you need it |
| `no-name` | A kata starts with what it is and its name | Write it on the first line, such as: plan "Movie night" |
| `no-quotes` | The words after “text” go in quotes | Write it like this: text "Wind down" |
| `no-steps` | It does nothing yet | Add a step under its name, such as: brightness 40 |
| `not-allowed` | A kata may not run “…” | Run it yourself, outside the kata |
| `not-last` | “Turn Wi-Fi off” cannot be taken back, and steps after it can | Move it to the end, so everything before it can still go back |
| `not-remembered` | This app remembers nothing called “…” | Add a line under its name: remember … as 0 |
| `only-in-app` | “…” is for an app, and this is a plan | Start the file with: app "Evening corner" |
| `other-program` | “…” is a program, and a kata runs only Takumi's own commands | Use one of the words that takumi kata words lists |
| `otherwise-alone` | “otherwise” needs an “if” right before it | Put it straight after the lines of that if, as far in as the if |
| `outside-limits` | “Turn Wi-Fi off” changes Wi-Fi, which this kata may not | Take it out, or add wifi to what it may change |
| `say-otherwise` | Kata says “otherwise” where other languages say “else” | Write it like this: otherwise |
| `step-in-app` | “…” needs a button around it | Write a button line, and this under it, two spaces further in |
| `too-long` | This is longer than a kata can be | Make two katas of it |
| `two-names` | A file holds one plan or one app | Put the other one in a file of its own |
| `undo-alone` | “undo” stands alone in its button | Give undo a button of its own |
| `unknown-area` | “…” is not something a kata can touch | Choose from: display, power, wifi, bluetooth, sound, focus, theme, apps, files |
| `unknown-blank` | Nothing fills in “…” | Put it in the word's first line too, or write what you mean |
| `unknown-control` | An app cannot show “…” like that | Choose from: brightness, volume |
| `unknown-if` | Kata cannot ask “…” | It can ask: battery below 40, plugged in, on battery, wifi is on, time is after 18:00, glasses is 8 |
| `unknown-item` | An app does not know “…” | An app is made of these lines: text, metric, show, slider, switch, button, field, choice, list, progress, remember, row, grid, section |
| `unknown-show` | An app cannot show “…” like that | Choose from: battery, brightness, volume, wifi, bluetooth, night light, do not disturb, power saver, theme, time |
| `unknown-word` | Kata does not know “…” | takumi kata words lists what it knows. To teach it your own, write “to …” at the edge, and its steps under it |
| `unlabelled` | “…” does not say what it changes, so a kata cannot run it | Use one of the words that takumi kata words lists |
| `word-taken` | “…” means something already | Give your word another name |
| `wrong-keep` | “…” does not go with what brightness 40 holds | Choose from: list brightness 40, show brightness 40, add "Milk" to brightness 40, clear brightness 40, clear ticked brightness 40 |
