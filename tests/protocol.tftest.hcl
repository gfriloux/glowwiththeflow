# Protocole personnalisé (`protocol`), par défaut tcp.

mock_provider "aws" {}

run "protocole_par_defaut_tcp" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      app = { name = "application", type = "ec2" }
    }
    flows = {
      clients_to_app_https = { from_cidr = ["0.0.0.0/0"], to = "app", port = 443 }
    }
  }

  assert {
    condition     = aws_security_group_rule.flows_ingress_cidr["clients_to_app_https"].protocol == "tcp"
    error_message = "Sans protocol explicite, le protocole doit être tcp."
  }
}

run "protocole_udp_est_propage" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      dns = { name = "dns", type = "ec2" }
    }
    flows = {
      clients_to_dns_53 = { from_cidr = ["0.0.0.0/0"], to = "dns", port = 53, protocol = "udp" }
    }
  }

  assert {
    condition     = aws_security_group_rule.flows_ingress_cidr["clients_to_dns_53"].protocol == "udp"
    error_message = "Le protocole udp doit être propagé jusqu'à la règle."
  }
}
