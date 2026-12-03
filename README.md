# lab-ansible

This repository is part of the lab for the NYU graduate class **CSCI-GA.2810-001: DevOps and Agile Methodologies** on using Ansible for Configuration Management.

This lab demonstrates how to use Ansible to create and configure Virtual Machines. While the majority of this course uses Platform as a Service, there are times when you may need to setup your own infrastructure in-house and it's important that even that is full automated.

## Setup (Recommended: Terraform + Multipass)

The lab now supports provisioning via **Terraform** and **Multipass**. This is the recommended setup for students because Vagrant keeps breaking its support for Docker as a provider so I needed a backup and it works pretty well. This will also show you what Terraform can do as an Infrastructure as Code tool.

### Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/downloads) >= 1.0
- [Multipass](https://multipass.run/) >= 1.13
- SSH key pair in the `keys/` directory (`id_rsa`, `id_rsa.pub`)
  - Generate one with: `cd keys && bash create-keys.sh`

### Commands

```bash
git clone https://github.com/nyu-devops/lab-ansible.git
cd lab-ansible
cd terraform
terraform init
terraform plan
terraform apply
multipass shell client
cd /vagrant/playbooks
```

You can now run `ansible` commands from the client VM. See **Running Ansible** below for details.

For full setup instructions, see [terraform/README.md](./terraform/README.md).

## Setup (Alternative: Vagrant + Docker)

For easy setup, you need to have [Vagrant](https://www.vagrantup.com/) and [Docker Desktop](https://www.docker.com/products/docker-desktop)
 installed. Then all you have to do is clone this repo and invoke vagrant:

```bash
git clone https://github.com/nyu-devops/lab-ansible.git
cd lab-ansible
vagrant up
vagrant ssh client
cd /vagrant
```

You can now run `ansible` commands.

## Setup (Alternative: Vagrant + VirtualBox)

**Note:** _This only works on Intel computers (not Apple Silicon)_

If you are using an Intel computer (macOS or Windows) you can also use [Vagrant](https://www.vagrantup.com/) and [VirtualBox](https://www.virtualbox.org/) installed. Then all you have to do is clone this repo and invoke vagrant:

```bash
git clone https://github.com/nyu-devops/lab-ansible.git
cd lab-ansible
vagrant up
vagrant ssh client
cd /vagrant
```

You can now run `ansible` commands.

## Running Ansible

The infrastructure in this repo will create three (3) virtual machines: **client**, **web**, and **db**. Each contains 256MB of memory so all together they will take up 768MB of memory on your laptop while running. The client machine is provided so that you don't have to install Ansible locally on your computer. The other two are a web server and database server which we will configure with Ansible from the client machine.

### Running with Multipass

If you are using Multipass you can ssh into the virtual machine with this command:

```bash
multipass shell client
```

### Running with Vagrant

If you are using Vagrant you can ssh into the virtual machine with this command:

```bash
vagrant ssh client
```

**Note:** _Because we have multiple virtual machines, you cannot simply use `vagrant ssh` without specifying the VM -- always use `vagrant ssh client` (Vagrant) or `multipass shell client` (Terraform/Multipass) to get to the client VM._

### Ping for testing connectivity

To see if everything is working you can `vagrant ssh client` or `multipass shell client` and issue the command:

```bash
cd /vagrant
ansible -m ping all
```

It will respond with:
```
web1 | FAILED! => {
    "changed": false,
    "failed": true,
    "module_stderr": "",
    "module_stdout": "bash: /usr/bin/python: No such file or directory\r\n",
    "msg": "MODULE FAILURE",
    "parsed": false
}
db1 | FAILED! => {
    "changed": false,
    "failed": true,
    "module_stderr": "",
    "module_stdout": "bash: /usr/bin/python: No such file or directory\r\n",
    "msg": "MODULE FAILURE",
    "parsed": false
}
```

What happened? Ansible needs Python installed on all of the nodes in order to work. We can fix this with Ansible by making sure that Python is installed first. Do so run the `prechecks.yaml` playbook like this:

```bash
ansible-playbook prechecks.yaml
```

This will respond with:
```
PLAY [Ensure connectivity to all nodes] ****************************************

TASK [Check if python is installed] ********************************************
ok: [web1]
ok: [db1]

TASK [Install python] **********************************************************
ok: [web1]
ok: [db1]

TASK [Ensure that aptitude is installed] ***************************************
changed: [web1]
changed: [db1]

PLAY RECAP *********************************************************************
db1                        : ok=3    changed=1    unreachable=0    failed=0
web1                       : ok=3    changed=1    failed=0
```

Now we can try and `ping` the nodes again with:

```bash
ansible -m ping all
```

It should respond with:
```
db1 | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
web1 | SUCCESS => {
    "changed": false,
    "ping": "pong"
}
```

### Ad-hock commands

You can run ad-hoc commands on servers if needed. Since this is not repeatable, you really should always create a `playbook` so that others will know what commands were run and they can run them again simply by running the playbook.

To run a command on all servers use `all` as the target and `-a` followed by the command:

```bash
ansible all -a 'sudo apt-get update -y'
```

This will run `sudo apt-get update -y` on all servers in the `inventory`.

## Using Playbooks

But the real power of Ansible is in its playbooks. To see which tasks will be executed when running a playbook use the `--list-tasks` flag:

```bash
ansible-playbook playbook.yaml --list-tasks
```

You should see output like the following:
```
playbook: playbook.yaml

  play #1 (all): Performing Package Maintenance on All nodes	TAGS: []
    tasks:
      Update and upgrade local packages	TAGS: []

  play #2 (webservers): 	TAGS: []
    tasks:
      Ensure that Apache is at the latest version	TAGS: []
      Start Apache Services	TAGS: []

  play #3 (dbservers): 	TAGS: []
    tasks:
      Ensure Redis is installed	TAGS: []
      Start Redis	TAGS: []

  play #4 (webservers:dbservers): 	TAGS: []
    tasks:
      Stop UFW NOW!!!	TAGS: []
```

### Using Dry Run mode

You can also run the playbooks in _Dry Run_ mode to check what would be changing if you actually ran it. Use the `--check` flag to do this:

```bash
ansible-playbook playbook.yaml --check
```

The check summary will have one failure:
```
PLAY RECAP *********************************************************************
db1                        : ok=2    changed=1    unreachable=0    failed=0
web1                       : ok=5    changed=3    unreachable=0    failed=1
```

That's OK because `apache2` is not installed so it cannot be started.

### Running a playbook

To run the playbook change your servers use:

```bash
ansible-playbook playbook.yaml
```

This will execute the commands that are in `playbook.yaml` and display output like the following:
```
PLAY [Performing Package Maintenance on All nodes] *****************************

TASK [setup] *******************************************************************
ok: [web1]
ok: [db1]

TASK [Update and upgrade local packages] ***************************************
changed: [db1]
changed: [web1]

PLAY ***************************************************************************

TASk [setup] *******************************************************************
ok: [web1]

TASK [Ensure that Apache is at the latest version] *****************************
changed: [web1]

TASK [Start Apache Services] ***************************************************
ok: [web1]

RUNNING HANDLER [restart apache2] **********************************************
changed: [web1]

PLAY ***************************************************************************

TASk [setup] *******************************************************************
ok: [db1]

TASk [Ensure Redis is installed] ***********************************************
changed: [db1]

TASk [Start Redis] *************************************************************
ok: [db1]

PLAY ***************************************************************************

TASk [setup] *******************************************************************
ok: [web1]
ok: [db1]

TASK [Stop UFW NOW!!!] *********************************************************
changed: [web1]
changed: [db1]

PLAY RECAP *********************************************************************
db1                        : ok=7    changed=3    unreachable=0    failed=0
web1                       : ok=8    changed=4    unreachable=0    failed=0
```

### Tips for debugging

The `debugging.yaml` file shows how to register variables during your run that contain information useful in debugging.

```bash
ansible-playbook debugging.yaml
```

Produces the following output:
```
PLAY [webservers] *************************************************************

GATHERING FACTS ***************************************************************
ok: [web1]

TASK: [Show how to register output] *******************************************
changed: [web1]

TASK: [Show what was saved is JSON] *******************************************
ok: [web1] => {
    "output_from_pwd": {
        "changed": true,
        "cmd": "pwd ",
        "delta": "0:00:00.001082",
        "end": "2017-04-26 14:02:43.714501",
        "invocation": {
            "module_args": "pwd",
            "module_name": "shell"
        },
        "rc": 0,
        "start": "2017-04-26 14:02:43.713419",
        "stderr": "",
        "stdout": "/home/vagrant",
        "stdout_lines": [
            "/home/vagrant"
        ]
    }
}

TASK: [Get return code from JSON output] **************************************
ok: [web1] => {
    "msg": "Return code was 0"
}

PLAY RECAP ********************************************************************
web1                       : ok=4    changed=1    unreachable=0    failed=0
```

You can also add the `-v` parameter when running a playbook to see the commands that are being executed:

```bash
ansible-playbook -v playbook.yaml
```

Will run the playbook with _verbose_ output.

## License

Copyright (c) 2016, 2026, John Rofrano. All rights reserved.

Licensed under the Apache License. See LICENSE

This repository is part of the NYU graduate class **CSCI-GA.2810-001: DevOps and Agile Methodologies** taught by [John Rofrano](http://cs.nyu.edu/~rofrano/), Adjunct Instructor, NYU Courant Institute, Graduate Division, Computer Science.
