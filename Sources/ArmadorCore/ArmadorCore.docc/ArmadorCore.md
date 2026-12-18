# ``ArmadorCore``

The decisions behind every armador command family, as pure, tested logic.

## Overview

ArmadorCore holds what each command decides: the arguments it passes to a tool, the lines it prints
and the verdict it reaches. The executable only runs programs and prints. ``GatheredFacts`` is what
`armador generate` gathers from an app or a Swift package, and ``ProjectKind`` tells the two apart;
``SwiftPackageGuard`` stops a command a package cannot serve. ``BuildInvocation`` and
``TestInvocation`` shape a build and a test run, ``SupportFiles`` the files every app receives,
``CodeMeasures`` the code's measures, and ``DocsCheckVerdict`` the DocC check.

## Topics

### The project

- ``GatheredFacts``
- ``ProjectKind``
- ``SwiftPackageGuard``
- ``SupportFiles``

### Builds and tests

- ``BuildInvocation``
- ``TestInvocation``

### Code and documentation

- ``CodeMeasures``
- ``DocsCheckVerdict``
