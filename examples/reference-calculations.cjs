const assert = require('node:assert/strict');
function vested(total, elapsed, cliff, duration) {
  if (elapsed < cliff) return 0n;
  return total * (elapsed > duration ? duration : elapsed) / duration;
}
assert.equal(vested(1000n,11n,12n,48n),0n);
assert.equal(vested(1000n,12n,12n,48n),250n);
assert.equal(vested(1000n,48n,12n,48n),1000n);
assert.equal(vested(1000n,60n,12n,48n),1000n);
console.log('Reference vesting calculations passed');
