# What did I do: wiki standup, then the weekly wiki report. About 25 seconds.
# The report's prose lines run to nearly 300 characters, so it is folded at the
# terminal's width, at spaces.
Output standup-report.gif
Set Height 860
Source settings.tape

Type "wiki standup"
Enter
Wait+Screen /Totals:/
Sleep 6s
Type "clear; wiki report | fold -s -w 128"
Enter
Wait+Screen /Needs you/
Sleep 8s
