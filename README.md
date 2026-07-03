# Small Infra on Swarm

A minimal, self-hosted infrastructure stack for Docker Swarm.

### Purpose

To provide the smallest practical infrastructure stack that lets developers self-host their services on Docker Swarm.

The project is intentionally opinionated and minimal. Every component is selected according to three principles:

* **Minimal**: Only the infrastructure services actually needed to run and operate self-hosted applications.
* **Lightweight**: Consume as little RAM, CPU, and disk space as possible, making the stack suitable for modest hardware.
* **CLI-first**: Favor tools that can be configured, operated, and automated primarily through the command line.

The infrastructure runs inside the same Docker Swarm cluster as the applications it supports. This allows developers to deploy their services alongside the infrastructure without relying on a large collection of external platforms or managed services.

### Status

Initial repository setup. Documentation and deployment instructions will be expanded as the project evolves.
