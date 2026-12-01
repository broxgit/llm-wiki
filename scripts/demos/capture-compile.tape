# A first capture and compile, seen from the terminal. About 25 seconds.
Output capture-compile.gif
Source settings.tape

Type "# Tell your agent something once. It saves a note:"
Enter
Sleep 500ms
Type `echo "Drop XML payloads after Q3: two customers left." | wiki capture harbor-api drop-xml`
Enter
Wait+Screen /captured: raw\/.*drop-xml\.md/
Sleep 2s
Type "wiki find xml"
Enter
Wait+Screen /waiting to be compiled/
Sleep 3s

# The compile is the agent's work at its next pause. It happens off screen.
Hide
Type `agent-compile.sh harbor-api drop-xml wiki/decisions/drop-xml-payloads.md "Drop XML payloads after Q3" "XML payloads end after Q3, because only two customers still send them." "XML payloads end after Q3. Only two customers still send them."; clear`
Enter
Sleep 4s
Show

Type "# At a pause, the agent turned the note into a page:"
Enter
Sleep 500ms
Type "wiki find xml"
Enter
Wait+Screen /Drop XML payloads after Q3/
Sleep 2s
Type "cat ~/wikis/harbor-api/wiki/decisions/drop-xml-payloads.md"
Enter
Wait+Screen /verified:/
Sleep 4s
