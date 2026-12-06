-- session
rex.unbind("cmd+k")
rex.bind("cmd+ctrl+k", "session.switch")

-- navigation
rex.bind("cmd+h", "pane.focus.left")
rex.bind("cmd+l", "pane.focus.right")
rex.bind("cmd+k", "pane.focus.up")
rex.bind("cmd+j", "pane.focus.down")

-- zoom
rex.unbind("cmd+enter")
rex.unbind("cmd+shift+enter")
rex.bind("cmd+enter", "pane.zoom")
