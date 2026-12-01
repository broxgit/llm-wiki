# Shared by every demo: one width, font, speed and theme, so the demos match. Each tape
# sets its own height, before it sources this. build.sh renders each tape with this file
# beside it. About 136 columns: the widest line any demo prints, other than wiki report's
# prose, which its tape folds.
Set Shell "bash"
Set FontSize 15
Set Width 1420
Set Padding 24
Set TypingSpeed 45ms
Set Framerate 15
Set PlaybackSpeed 1.0
Set Theme { "name": "llm-wiki demo", "black": "#1d1f21", "red": "#e06c75", "green": "#98c379", "yellow": "#e5c07b", "blue": "#61afef", "magenta": "#c678dd", "cyan": "#56b6c2", "white": "#d7dae0", "brightBlack": "#7f848e", "brightRed": "#e88388", "brightGreen": "#a9d18e", "brightYellow": "#f0d197", "brightBlue": "#82c0f5", "brightMagenta": "#d49ee6", "brightCyan": "#7ccbd4", "brightWhite": "#ffffff", "background": "#1d1f21", "foreground": "#d7dae0", "selection": "#3e4451", "cursor": "#d7dae0" }

# The sandbox's settings, before anything is shown: build.sh wrote demo-env.sh in the
# folder vhs runs in. It moves HOME into the sandbox and sets the prompt to "$ ".
Hide
Type "source ./demo-env.sh"
Enter
Wait+Screen /demo-ready/
Type "clear"
Enter
Show
