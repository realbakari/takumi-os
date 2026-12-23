// Keep your app's rules independent of its drawing code.
var goal = 12;
function move(count, change) { return Math.max(0, Math.min(goal, count + change)); }
function fraction(count) { return move(count, 0) / goal; }
