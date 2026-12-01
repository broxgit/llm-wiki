# The tour: what it builds, and how it opens. About 20 seconds.
Output tour-opening.gif
Source settings.tape

Type "wiki tour"
Enter
Wait+Screen /Say this to it/
Sleep 3s
Type "clear; wiki tour --guide | sed -n 's/^> //p' | fold -s -w 110"
Enter
Wait+Screen /Do you want those/
Sleep 7s
