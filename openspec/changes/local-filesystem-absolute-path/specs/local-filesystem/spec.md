# Local filesystem

## Purpose

Define how `LocalFileSystem` opens a directory as the root for resource lookups.

## ADDED Requirements

### Requirement: Open an existing absolute directory
When given an existing absolute directory as its root, `LocalFileSystem` SHALL open that directory regardless of the main program's location.

#### Scenario: Eval main module in another directory
- **GIVEN** the current working directory and the main module's directory are different
- **WHEN** an eval program constructs `LocalFileSystem` with the absolute path of the working directory
- **THEN** resource lookups are rooted in the supplied directory
