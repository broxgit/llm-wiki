# Asking the agent: "Give me today's stand-up update"
# The answer was recorded once from a real Claude Code session by record.sh, and is
# replayed here by chat.py, which says so on screen. No agent runs. The answer is shown
# from its start; where it goes on, it stops at a paragraph and shows an ellipsis.
Output chat-standup.gif
Set Height 580
Source settings.tape

Hide
Type "clear && chat standup --keep 3"
Enter
Sleep 1s
Show
Sleep 1500ms
Type "Give me today's stand-up update"
Enter
Wait+Screen /…/
Sleep 7s
