# ``ReleaseCore``

The release domain armador shares with every command: running programs, logging, and the app's
identity and versions.

## Overview

ReleaseCore holds the logic every command family builds on and has no command-line parser of its own,
so it stays testable on its own. ``Shell`` launches every external program and fails with a
``CommandError``; ``ArmadorLog`` carries every status line. ``AppContextStore`` holds the facts gathered
from the app, which ``AppIdentity`` turns into names, and ``ReleaseLayout`` places a release's files.
``VersionComputer`` and ``ReleaseVersion`` decide a release's version.

## Topics

### Running programs

- ``Shell``
- ``CommandError``
- ``BrokenPipe``

### The app and its release

- ``AppContextStore``
- ``AppIdentity``
- ``ReleaseLayout``
- ``ReleaseVersion``
- ``VersionComputer``

### Logging

- ``ArmadorLog``
