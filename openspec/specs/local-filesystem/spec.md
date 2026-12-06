# local-filesystem Specification

## Purpose
Define how `LocalFileSystem` opens a directory as the root for resource lookups.

## Requirements

### Requirement: Open an existing absolute directory
When given an existing absolute directory as its root, `LocalFileSystem` SHALL open that directory regardless of the main program's location.

#### Scenario: Eval main module in another directory
- **GIVEN** the current working directory and the main module's directory are different
- **WHEN** an eval program constructs `LocalFileSystem` with the absolute path of the working directory
- **THEN** resource lookups are rooted in the supplied directory

#### Scenario: Literal backslash in a POSIX directory name
- **GIVEN** the name of an existing POSIX directory contains a literal backslash
- **WHEN** a program passes its absolute path to `LocalFileSystem`
- **THEN** resource lookups use the directory with the literal backslash in its name
