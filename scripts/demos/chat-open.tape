# Asking the agent: "What are my open tasks?"
# The answer was recorded once from a real Claude Code session by record.sh, and is
# replayed here by chat.py, which says so on screen. No agent runs. The answer is shown
# from its start; where it goes on, it stops at a paragraph and shows an ellipsis.
Output chat-open.gif
Set Height 440
Source settings.tape

Hide
Type "clear && chat open --keep 2"
Enter
Sleep 1s
Show
Sleep 1500ms
Type "What are my open tasks?"
Enter
Wait+Screen /…/
Sleep 7s
