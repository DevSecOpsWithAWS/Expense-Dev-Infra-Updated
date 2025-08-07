#!/bin/bash


dnf install ansible -y

ansible-pull -i localhost, -U https://github.com/DevSecOpsWithAWS/Expense-Ansible-Roles-Updated-tf.git main.yaml -e COMPONENT=frontend -e ENVIRONMENT=$1
