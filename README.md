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

### Proxy

The next tunnel forwards [Traefik's dashboard](https://doc.traefik.io/traefik/reference/install-configuration/api-dashboard) to local port **`50080`**.

```bash
ssh -f -N -L 50080:localhost:50080 REPLACE_WITH_SSH_HOST_NAME
```

Traefik exposes port **`80`** as the default ingress for services running in the cluster. If the proxy host has a public IP, or a domain name pointing to it, you can use it directly to access the service(s) managed by Traefik.

If you can't reach the proxy through a public IP or domain name, use the following command to forward the port to local port **`51080`**.

```bash
ssh -f -N -L 51080:localhost:80 REPLACE_WITH_SSH_HOST_NAME
```

To expose the service to the LAN, use the following command. Note that it binds to all network interfaces (`0.0.0.0`); adjust as needed.

```bash
ssh -f -N -L 0.0.0.0:51080:localhost:80 REPLACE_WITH_SSH_HOST_NAME
```

### Git Repository

The following command forwards the repository's remote port to local port **`50022`**.

```bash
ssh -f -N -L 50022:localhost:50022 REPLACE_WITH_SSH_HOST_NAME
```

### CI/CD

The following command creates a tunnel to access [Laminar's dashboard](https://laminar.ohwg.net/docs.html#Service-configuration) at local port **`50081`**.

```bash
ssh -f -N -L 50081:localhost:50081 REPLACE_WITH_SSH_HOST_NAME
```

### Summary

The following is a summary of all the commands above, forwarding every service to a local port.

```bash
ssh -f -N -L 50000:/var/run/docker.sock REPLACE_WITH_SSH_HOST_NAME
ssh -f -N -L 50022:localhost:50022 REPLACE_WITH_SSH_HOST_NAME
ssh -f -N -L 50080:localhost:50080 REPLACE_WITH_SSH_HOST_NAME
ssh -f -N -L 50081:localhost:50081 REPLACE_WITH_SSH_HOST_NAME
ssh -f -N -L 0.0.0.0:51080:localhost:80 REPLACE_WITH_SSH_HOST_NAME
```

The following table shows which service each port maps to.

| Port              | Service                            |
| :---------------- | :--------------------------------- |
| `localhost:50000` | Docker Daemon                      |
| `localhost:50022` | Soft Serve (git repository server) |
| `localhost:50080` | Traefik Dashboard (HTTP proxy)     |
| `localhost:50081` | Laminar Dashboard (CI/CD)          |
| `localhost:51080` | Deployed Applications              |

## Labels

This section sets the labels that determine which node each service is deployed to. A single node can have more than one label.

Make sure to replace the `REPLACE_WITH_NODE_NAME` placeholder with the name of the node where you want to set the label.

Each label in the following list must be set **only once**, on the node of your choice, since only one instance (replica) runs for each of these services: one container registry and one code repository.

```bash
docker node update --label-add si.service.registry=true REPLACE_WITH_NODE_NAME
docker node update --label-add si.service.repo=true REPLACE_WITH_NODE_NAME
```

The following labels must be set on **manager** nodes; they will not work on nodes with the _worker_ role.

* **Proxy**: You can set this label on **multiple** managers, but at least one selected node needs a public IP for the proxy to listen for incoming requests.
* **CI/CD**: Set this label on **one** manager, since the daemon and client each run as a single instance. The selected node **must** be the one your Docker CLI client interacts with, because you will need to copy files into it.

```bash
docker node update --label-add si.service.proxy=true REPLACE_WITH_NODE_NAME
docker node update --label-add si.service.cicd=true REPLACE_WITH_NODE_NAME
```

## Container Registry

Instead of pushing and pulling container images from Docker Hub or another external registry, this stack deploys a local registry. Benefits include faster pulls, lower bandwidth usage, reduced cost, and keeping artifacts in a private environment.

The local registry uses the [CNCF](https://www.cncf.io) [Distribution](https://github.com/distribution/distribution) project. It also works as a pull-through cache: whenever an image isn't already cached, it's pulled from Docker Hub, stored in the cache, and served from there on subsequent requests.

### Network

Use the next command to create the registry network.

```bash
docker network create \
    --driver overlay \
    --attachable \
    si_registry
```

### Deploy

Use the next command to deploy the registry services.

```bash
docker stack deploy \
    --compose-file stack/registry.yaml \
    si_registry
```

### Test

Use the following commands to verify that the pull-through cache and local registry are working correctly.

**First Test**: Pull the classic `hello-world` image to test the pull-through cache.

```bash
docker pull hello-world
```

Tag the image for the local registry.

```bash
docker tag hello-world localhost:5000/foo/bar
```

**Second Test**: Push the image to the local registry.

```bash
docker push localhost:5000/foo/bar
```

Remove the local image.

```bash
docker rmi hello-world localhost:5000/foo/bar
```

**Third Test**: Pull the new image (tag) from the local registry.

```bash
docker pull foo/bar
```

Remove the local `foo/bar` image.

```bash
docker rmi foo/bar
```

### Garbage Collection

If you need to free disk space, you can run the registry garbage collector.

Distribution recommends running garbage collection with the registry read-only or stopped, since GC is a mark-and-sweep operation: if an image is uploaded while GC runs, its layers could be incorrectly removed.

You can stop incoming requests to the registry by setting a deploy constraint that can never be satisfied, using the command below. This removes all running instances of the proxies.

```bash
docker service update \
    --detach \
    --constraint-add 'node.labels.invalid_tag_to_stop_haproxy == true' \
    si_registry_haproxy
```

Now run the garbage collector on the registry with the following command. It must be executed on the node where the registry container is running.

```bash
docker exec -it \
    $(docker ps | grep si_registry_distribution | cut -d' ' -f1 | head -n1) \
        /bin/registry garbage-collect \
        --delete-untagged /etc/distribution/config.yml
```

After the garbage collector finishes, remove the _invalid_ constraint to redeploy the proxies.

```bash
docker service update \
    --detach \
    --constraint-rm 'node.labels.invalid_tag_to_stop_haproxy == true' \
    si_registry_haproxy
```

## HTTP Proxy

This section sets up [Traefik](https://github.com/traefik/traefik) as the HTTP proxy.

From the official project page:

> Traefik is a leading modern open source reverse proxy and ingress controller that makes deploying services and APIs easy. Traefik integrates with your existing infrastructure components and configures itself automatically and dynamically.

### Network

Create the network where the proxy will run.

```bash
docker network create \
    --driver overlay \
    --attachable \
    si_proxy
```

### Deploy

Deploy the proxy.

```bash
docker stack deploy \
    --compose-file stack/proxy.yaml \
    si_proxy
```

### Dashboard

Once the deployment finishes, you can access Traefik's dashboard at [http://localhost:50080/](http://localhost:50080/).

If the dashboard does not load, first check if you have forwarded the port, then wait a few seconds and refresh the page. Services may take a short time to become available.

## Code Repository

This section sets up [Soft Serve](https://github.com/charmbracelet/soft-serve) as a self-hosted Git server to store your projects.

### SSH Keys

You will need an SSH key pair to access and manage the repository. If you don't have one, the following example shows how to create it.

```bash
ssh-keygen -t ed25519 -C "admin@soft" -f ~/.ssh/for_repo_admin
```

Save the public key as a Swarm secret; it will be used by the deployed service.

```bash
cat ~/.ssh/for_repo_admin.pub | sed 's/\s\+admin@soft$//' | docker secret create si_repo_admin_key_pub -
```

### Network

Create the repository network.

```bash
docker network create \
    --driver overlay \
    --attachable \
    si_repo
```

### Deploy

Deploy the repository.

```bash
SECRET_ADMIN_KEY_PUB=si_repo_admin_key_pub \
docker stack deploy \
    --compose-file stack/repo.yaml \
    si_repo
```

### Set Up Admin

Assuming the port has already been forwarded, verify that you can access the server by running the following command.

```bash
ssh localhost \
    -i ~/.ssh/for_repo_admin \
    -o IdentitiesOnly=yes \
    -o StrictHostKeyChecking=no \
    -o UserKnownHostsFile=/dev/null \
    -p 50022 -q \
    info
```

The output should be similar to:

```
Username: admin
Admin: true
Public keys:
  ssh-ed25519 AAAAC3...
```

If the connection fails, verify that the port is correctly exposed and that the container is running.

To simplify usage of **Soft Serve**, add the following configuration to your `~/.ssh/config` file. For more details, see the [official documentation](https://github.com/charmbracelet/soft-serve?tab=readme-ov-file#server-access).

```bash
Host soft-admin
  Hostname localhost
  Port 50022
  IdentityFile ~/.ssh/for_repo_admin
  IdentitiesOnly yes
  StrictHostKeyChecking no # Not for production
  UserKnownHostsFile /dev/null # Not for production
  LogLevel QUIET
```

Verify the configuration works with the following command:

```bash
ssh soft-admin info
```

### Set Up Authentication

Update the [authentication](https://github.com/charmbracelet/soft-serve?tab=readme-ov-file#authentication) settings.

Disable keyless connections:

```bash
ssh soft-admin settings allow-keyless false
```

Disable anonymous access:

```bash
ssh soft-admin settings anon-access no-access
```

### Set Up Main User(s)

Create an SSH key pair for the main user. This example uses the username `member`, change it as needed and create as many users as required. SSH keys serve as the user's identity, so a key assigned to one user cannot be assigned to another. Attempting to do so results in a duplicate key value violation error.

```bash
ssh-keygen -t ed25519 -C "member@soft" -f ~/.ssh/for_repo_member
```

Create the user on the Git server.

```bash
ssh soft-admin user create member
```

Add the user's public key.

```bash
ssh soft-admin user add-pubkey member "$(cat ~/.ssh/for_repo_member.pub | sed 's/\s\+member@soft$//')"
```

Add the following configuration to `~/.ssh/config`.

```bash
Host soft
  Hostname localhost
  Port 50022
  IdentityFile ~/.ssh/for_repo_member
  IdentitiesOnly yes
  StrictHostKeyChecking no # Not for production
  UserKnownHostsFile /dev/null # Not for production
  LogLevel QUIET
```

Verify access:

```bash
ssh soft info
```

Expected output:

```
Username: member
Admin: false
Public keys:
  ssh-ed25519 AAAAC3...
```

### Guest User

Create an SSH key pair for the guest user, which will be used by the CI/CD system.

```bash
ssh-keygen -t ed25519 -N '' -C "guest@soft" -f ~/.ssh/for_repo_guest
```

Save the private key as a secret.

```bash
cat ~/.ssh/for_repo_guest | docker secret create si_repo_guest_key -
```

Create the user.

```bash
ssh soft-admin user create guest
```

Add the public key.

```bash
ssh soft-admin user add-pubkey guest "$(cat ~/.ssh/for_repo_guest.pub | sed 's/\s\+guest@soft$//')"
```

## CI/CD

This section builds a simple **Continuous Integration / Continuous Delivery** system. Each time code is pushed to the repository, the Git server triggers a [webhook](https://en.wikipedia.org/wiki/Webhook) in the CI/CD system, which fetches the changes, builds a new image, and deploys it to the cluster.

We will use:

* [laminar](https://github.com/ohwgiles/laminar): A lightweight CI.
* [webhookd](https://github.com/ncarlier/webhookd): A webhook handler.

Laminar does not support webhooks directly, so **webhookd** acts as a bridge.

### Container Images

#### Laminar CI Daemon

This step builds the container image for the Laminar CI daemon. The image includes the Docker CLI so that integration scripts can run Docker commands during the build and deployment process.

The build process requires two arguments related to the Docker daemon already in use:

- `DOCKER_CLI_VERSION`: The version of the CLI.
- `DOCKER_API_VERSION`: The version of the API used for the interaction between the CLI client and the daemon.

You can retrieve these values dynamically as follows.

```bash
DOCKER_CLI_VERSION=$(docker version --format '{{.Server.Version}}' | sed -En 's#^([0-9.]+).*$#\1#p')
DOCKER_API_VERSION=$(docker version --format '{{.Server.APIVersion}}')
```

Alternatively, set the environment variables manually. Check the [release notes](https://docs.docker.com/engine/release-notes/) to find the version that best matches your requirements. As a reference, the table below lists three CLI versions covering all API versions available at the time of writing.

| CLI        | Min. API | Max. API | Typical use                                                  |
| :--------- | :------: | :------: | :----------------------------------------------------------- |
| `20.10.24` | `1.12`   | `1.41`   | Very common long-lived server release                        |
| `28.5.2`   | `1.24`   | `1.51`   | Cover gap between `20.10.24` and `29.7.2`                    |
| `29.7.2`   | `1.44`   | `1.55`   | Latest features, attestation APIs, newest container features |

After setting the environment variables, run the following command to build the Laminar image.

```bash
DOCKER_BUILDKIT=1 \
docker build \
    --force-rm \
    --memory 500m \
    --file ./cicd/Containerfile.laminar \
    --tag localhost:5000/smallinfra/laminar-server \
    --build-arg "DOCKER_CLI_VERSION=${DOCKER_CLI_VERSION}" \
    --build-arg "DOCKER_API_VERSION=${DOCKER_API_VERSION}" \
    --target laminar-server \
    ./cicd/
```

Push it to the local registry.

```bash
docker push localhost:5000/smallinfra/laminar-server
```

#### Webhook (Laminar Client)

Next, build the image containing Laminar's CLI client and the webhook service.

```bash
DOCKER_BUILDKIT=1 \
docker build \
    --force-rm \
    --memory 500m \
    --file ./cicd/Containerfile.laminar \
    --tag localhost:5000/smallinfra/laminar-client \
    --target laminar-client \
    ./cicd/
```

Push the image to the local registry.

```bash
docker push localhost:5000/smallinfra/laminar-client
```

Remove the temporary images created during the build process.

```bash
docker rmi localhost:5000/smallinfra/laminar-server
docker rmi localhost:5000/smallinfra/laminar-client
```

### Network

Create the network for the CI/CD service.

```bash
docker network create \
    --driver overlay \
    --attachable \
    si_cicd
```

### Deploy

Deploy the CI/CD stack.

```bash
SECRET_GUEST_KEY=si_repo_guest_key \
docker stack deploy \
    --compose-file stack/cicd.yaml \
    si_cicd
```

### Dashboard

Once the deployment finishes, and if the port has been forwarded, you can access Laminar's dashboard at [http://localhost:50081/](http://localhost:50081/).

### Set Up Laminar

Copy the scripts and configuration files for Laminar into the container, starting with the jobs.

```bash
docker cp ./cicd/jobs/. $(docker ps | grep si_cicd_laminar | cut -d' ' -f1):/var/lib/laminar/cfg/jobs/
```

To verify that the jobs were copied correctly, run a test job with the following command and check its execution in the dashboard.

```bash
docker exec -it $(docker ps | grep si_cicd_laminar | cut -d' ' -f1) bash -c 'laminarc queue hello foo=bar'
```

### Set Up Webhookd

Copy the webhook scripts into the container running the service with the following command.

```bash
docker cp ./cicd/hooks/. $(docker ps | grep si_cicd_webhook | cut -d' ' -f1):/var/lib/webhook/
```

Verify that the scripts were copied correctly by triggering a test webhook with the following command.

```bash
docker run --rm -it --network si_cicd alpine wget \
    -qO- \
    --header="Content-Type: application/json" \
    --post-data='{"name": "John", "age": 30}' \
    http://webhook.cicd.si.internal/hello
```

## Build Pipeline

This section sets up a simple, opinionated build process for the self-hosted CI/CD system. It is entirely optional, you can skip it and use your own solution, such as [just](https://github.com/casey/just), [task](https://github.com/go-task/task), [make](https://en.wikipedia.org/wiki/Make_%28software%29), [invoke](https://github.com/pyinvoke/invoke), [dax](https://github.com/dsherret/dax), or similar tools.

The build process consists of two main files:

* `laminar.sh`: Located under `pipe/hooks`, this script serves as the entry-point webhook. When triggered by a change in the code repository, it runs the **dispatcher** script.
* `dispatcher.run`: Located under `pipe/jobs`, this is the entry-point job of the build process. It reads the repository information passed by the `laminar` webhook, finds files whose names start with the repository's name, and runs them one by one in alphabetical order.

Use the following command to copy the dispatcher script into the Laminar container.

```bash
docker cp ./pipe/jobs/. $(docker ps | grep si_cicd_laminar | cut -d' ' -f1):/var/lib/laminar/cfg/jobs/
```

Use the following command to copy the webhook script into the webhookd container.

```bash
docker cp ./pipe/hooks/. $(docker ps | grep si_cicd_webhook | cut -d' ' -f1):/var/lib/webhook/
```

You are responsible for writing the scripts that build your application(s). However, the file name of these scripts **must** start with the name of the related code repository. If your repository is named `my_code`, the scripts must start with `my_code` and end with `.run` (for example, `my_code_01.run`, `my_code_02.run`, etc.).

Besides Laminar's environment variables, your scripts will also receive the following environment variables:

* `DISPATCH_ID`: Unique ID assigned to the pipeline being executed.
* `REPO_EVENT`: Event of the repository that triggered the build process.
* `REPO_NAME`: Name of the repository.
* `REPO_BRANCH`: Name of the branch.
* `REPO_COMMIT`: Commit hash.

The following diagram shows the flow from a code update to CI/CD script execution.

```mermaid
flowchart TD
    A["Repo Change"] -->|"Trigger"| B["Webhook"]
    B -->|"Run"| C["Dispatcher"]
    C -->|"Execute"| G["Repo Scripts"]
```
