import QtQuick

QtObject {
  id: root

  property real remainder: 0

  function take(delta) {
    if (delta === 0) {
      return 0
    }
    if (delta * root.remainder < 0) {
      root.remainder = 0
    }
    const total = root.remainder + delta
    const notches = Math.trunc(total / 120)
    root.remainder = total - notches * 120
    return notches
  }
}
