# Small Infra on Swarm

A minimal, self-hosted infrastructure stack for Docker Swarm.

## Purpose

To provide the smallest practical infrastructure stack that lets developers self-host their services on Docker Swarm.

The project is intentionally opinionated and minimal. It contains the declarative Docker Swarm stack files (`.yaml`), container build files, CI/CD scripts, webhook scripts, and other artifacts used to deploy and manage self-hosted services.

Every component is selected according to three principles:

* **Minimal**: Only the infrastructure services actually needed to run and operate self-hosted applications.
* **Lightweight**: Consume as little RAM, CPU, and disk space as possible, making the stack suitable for modest hardware.
* **CLI-first**: Favor tools that can be configured, operated, and automated primarily through the command line.

The infrastructure runs inside the same Docker Swarm cluster as the applications it supports. This allows developers to deploy their services alongside the infrastructure without relying on a large collection of external platforms or managed services.

## Requirements

- A **Docker Swarm** cluster.
- The `docker` CLI configured to interact with the cluster.
- The `ssh` client and `ssh-keygen` command line apps.

## Cluster

If you prefer a production-like approach, you can create a cluster of cloud servers using the [routehub-tofu](https://github.com/tandiljuan/routehub-tofu) project, or a cluster of local VMs by following the [Cloud Lab with QEMU](https://github.com/tandiljuan/ansible-docker-swarm/blob/master/cloud_lab_qemu.md) instructions.

Once the cluster is running, whether in the cloud or as local VMs, bootstrap it with the [ansible-docker-swarm](https://github.com/tandiljuan/ansible-docker-swarm) project using [Ansible](https://github.com/ansible/ansible) to get a working Docker Swarm.

For a local development environment, you can use [dsd](https://github.com/tandiljuan/dsd), which runs Docker Swarm inside Docker containers.

## Stack

The infrastructure stack is composed of:

* [Soft Serve](https://github.com/charmbracelet/soft-serve): A self-hosted Git server.
* [Distribution](https://github.com/distribution/distribution): A private container registry.
* [Laminar](https://github.com/ohwgiles/laminar) + [webhookd](https://github.com/ncarlier/webhookd): A simple CI/CD pipeline.
* [Traefik](https://github.com/traefik/traefik): An HTTP reverse proxy and load balancer.

## SSH Tunneling (Port Forwarding)

This section assumes the Swarm cluster sits behind a firewall, with only the HTTP and SSH ports open and accessible from the outside. Cluster and firewall configuration are outside the scope of this document.

To access the services running inside the Swarm cluster, use [SSH port forwarding](https://man.openbsd.org/ssh#l).

Start with the tunnel for the Docker daemon, which should already be running. The following sections create tunnels for each service deployed later in this document: the proxy, container registry, code repository, and CI/CD system.

Replace the `REPLACE_WITH_SSH_HOST_NAME` placeholder with the SSH host name of a manager node in the Swarm cluster. This assumes the host name is already configured in your [SSH config file](https://man.openbsd.org/ssh_config).

### Docker

The following command forwards the Docker daemon's remote socket to local port **`50000`**.

```bash
ssh -f -N -L 50000:/var/run/docker.sock REPLACE_WITH_SSH_HOST_NAME
```

To manage the Swarm cluster remotely from the local CLI, set up a [Docker context](https://github.com/tandiljuan/ansible-docker-swarm#managing-docker-swarm-from-the-host).

```bash
docker context create my-swarm --docker "host=tcp://127.0.0.1:50000"
```

Then run the following command to use the context you just created.

```bash
docker context use my-swarm
```

From this point, when the `my-swarm` context is active, the Docker CLI manages the Swarm cluster.
