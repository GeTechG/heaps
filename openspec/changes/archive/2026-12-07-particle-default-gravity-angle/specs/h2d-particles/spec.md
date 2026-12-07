# 2D Particles Spec Delta

## Purpose

Define how the default gravity angle affects motion in programmatically created 2D particle groups.

## ADDED Requirements

### Requirement: Default gravity angle applies on the first update

Programmatically created 2D particle groups SHALL apply gravity straight down from the first particle update when the gravity angle is left at its default.

#### Scenario: Default angle with zero gravity

- **WHEN** a new group with zero gravity and a finite initial particle position and velocity updates for the first time with a finite time step
- **THEN** gravity leaves the velocity unchanged and the position remains finite

#### Scenario: Default angle with positive gravity

- **WHEN** a new group with positive gravity first updates a stationary particle with a positive finite time step
- **THEN** gravity increases the downward velocity and leaves the horizontal velocity unchanged
