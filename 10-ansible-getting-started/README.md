# 10 – Ansible Getting Started

My first steps with **Ansible** (90DaysOfDevOps, Day 63–65).
In project 09, Terraform created an EC2 server and installed nginx with `user_data`.
Here, the nginx setup moves to **Ansible**: Terraform builds the server, Ansible configures it.

## The big picture

> **Terraform = the builder** (builds the house and its doors: server, security group)
> **Ansible = the interior designer** (furnishes the inside: nginx, web page, settings)

```mermaid
flowchart LR
    PC["My PC<br/>(control node)"]
    subgraph AWS["AWS eu-north-1"]
        EC2["EC2 server<br/>(managed node)<br/>nginx"]
    end
    User["Browser"]

    PC -- "1. terraform apply<br/>(project 09)" --> AWS
    PC -- "2. ansible-playbook<br/>(over SSH, port 22)" --> EC2
    User -- "3. HTTP, port 80" --> EC2
```

## Folder structure

```
10-ansible-getting-started/
├── inventory.ini.example   # template, copy to inventory.ini
├── inventory.ini           # real server IP (git-ignored)
├── nginx.yml               # the playbook
└── files/
    ├── index.html          # custom web page
    └── security.conf       # nginx config: hide version
```

## Key concepts

### Agentless
Ansible does **not** install anything on the server. It connects with **SSH** and runs its modules with **Python** (already on Ubuntu).

### Inventory
A list of servers, grouped. Our group is `web`.

```ini
[web]
x.x.x.x ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/devops-journey
```

`ansible_ssh_private_key_file` is the Ansible version of `ssh -i`.
`inventory.ini` holds a real IP, so it is **not** in Git. Only the `.example` file is.

### Ad-hoc commands
One-off tasks from the terminal:

```bash
ansible web -i inventory.ini -m ping
```

### Idempotency
Running the same thing twice gives the same result. The second run changes nothing.

| Module | Type | Second run |
|---|---|---|
| `apt` | **state** ("nginx should be installed") | `ok` (checks first, does nothing) |
| `command` | **action** ("run this command") | always `changed` (Ansible can't know what it did) |

Rule: if a module exists for the job, use it. `command` / `shell` is the last option.

### Playbook
A **recipe** file in YAML. Three layers:

```mermaid
flowchart TD
    P["Playbook (nginx.yml)"] --> PL["Play<br/>hosts: web<br/>become: true"]
    PL --> T1["Task: Install nginx<br/>(apt)"]
    PL --> T2["Task: nginx running + enabled<br/>(service)"]
    PL --> T3["Task: Deploy custom index page<br/>(copy)"]
    PL --> T4["Task: Hide nginx version<br/>(copy + notify)"]
    T4 -. "only if changed" .-> H["Handler: Reload nginx<br/>(service: reloaded)"]
```

- **Play** = which servers (`hosts`) and how (`become: true` = sudo)
- **Task** = one step, one module call
- `hosts: web` is inside the playbook. The inventory file is given on the command line with `-i`.

### copy module
Copies a file **from my PC to the server**.
- `src`: relative path on my PC (`files/index.html`). No leading `/`!
- `dest`: full path on the server (`/var/www/html/index.html`)

Changing the page = edit the HTML + run the playbook again.
**No new server, same IP.** With `user_data` the server had to be recreated (`-/+`).

### Handlers
A task that runs **only when notified**.

- A task with `notify: Reload nginx` sends a signal **only if it is `changed`**.
- Handlers run **at the end**, and **only once**, even if many tasks notify them.
- `notify` text and handler `name` must match **exactly**.

Why not just add a "restart nginx" task?
1. It would run every time, even with no change.
2. It would always be `changed`, so the recap would never show `changed=0`.
3. A restart stops nginx for a moment (downtime).

`reloaded` vs `restarted`: **reload** reads the new config without stopping nginx. **restart** stops and starts it.

## How to run

```bash
# 1. Build the server (project 09)
cd ../09-terraform-aws-ec2
terraform plan
terraform apply            # note server_public_ip

# 2. Put the new IP into inventory.ini, then connect once
ssh -i ~/.ssh/devops-journey ubuntu@<server_ip>   # answer "yes", then exit
cd ../10-ansible-getting-started
ansible web -i inventory.ini -m ping              # expect "pong"

# 3. Dry run (like terraform plan)
ansible-playbook -i inventory.ini nginx.yml --check --diff

# 4. Real run
ansible-playbook -i inventory.ini nginx.yml

# 5. Check
curl -I http://<server_ip>   # Server: nginx (no version)
```

### What the recap should show

| Run | changed | Why |
|---|---|---|
| New server | 4 | install + 2 copies + handler (nginx starts by itself after install) |
| Again, no edits | 0 | everything is already in the wanted state, handler does not run |
| After editing `index.html` | 1 | only the page is copied |

## Lessons learned / traps

- **`--check` is a guess.** On a new server, the service task fails in check mode because nginx is not really installed yet.
- **REFUSED vs TIMED_OUT** in the browser:
  - `ERR_CONNECTION_REFUSED` → door open, nobody inside (nginx not running) → Ansible side
  - `ERR_CONNECTION_TIMED_OUT` → door closed (security group) → Terraform side
- **My public IP changes** (home / university). Compare `curl ifconfig.me` with `my_ip` in `09/terraform.tfvars`, or SSH times out.
- **Host key warning** on a new server is normal: new server, new fingerprint.
- **Committed a secret-ish file by mistake?** `git rm --cached <file>` stops tracking it but keeps it on disk. Then add it to `.gitignore`.
- **`git add . <file>`** adds everything, because `.` means "all".

## Cleanup

```bash
cd ../09-terraform-aws-ec2
terraform destroy          # expect "6 to destroy"
terraform state list       # should be empty
```
