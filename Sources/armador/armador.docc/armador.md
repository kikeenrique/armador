# ``armador``

The `armador` command-line tool: the tasks an app built with Tuist, or a Swift package, runs
through mise.

## Overview

The executable reads the command line and runs each command. What a command decides lives in
ArmadorCore and ReleaseCore, where logic tests hold it; the executable launches the programs and
prints. `armador help` lists the commands, and the commands page of armador's documentation
describes each one.
