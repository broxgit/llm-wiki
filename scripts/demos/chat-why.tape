# Asking the agent: "Why is the delivery queue in Postgres and not Redis?"
# The answer was recorded once from a real Claude Code session by record.sh, and is
# replayed here by chat.py, which says so on screen. No agent runs. The answer is shown
# from its start; where it goes on, it stops at a paragraph and shows an ellipsis.
Output chat-why.gif
Set Height 460
Source settings.tape

Hide
Type "clear && chat why --keep 3"
Enter
Sleep 1s
Show
Sleep 1500ms
Type "Why is the delivery queue in Postgres and not Redis?"
Enter
Wait+Screen /…/
Sleep 7s
