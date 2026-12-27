# Protocole personnalisé (`protocol`), par défaut tcp, et valeurs refusées.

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

run "protocole_numerique_est_accepte" {
  command = plan

  variables {
    vpc = "vpc-test"
    ressources = {
      vpn = { name = "vpn", type = "ec2" }
    }
    flows = {
      clients_to_vpn_esp  = { from_cidr = ["0.0.0.0/0"], to = "vpn", port = 0, protocol = "50" }
      clients_to_vpn_ping = { from_cidr = ["0.0.0.0/0"], to = "vpn", port = 8, protocol = "ICMP" }
    }
  }

  assert {
    condition     = length(aws_security_group_rule.flows_ingress_cidr) == 2
    error_message = "Un numéro de protocole IANA et un nom en majuscules doivent être acceptés."
  }
}

run "rejette_protocole_inconnu" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", port = 443, protocol = "tpc" }
    }
  }

  expect_failures = [var.flows]
}

run "rejette_numero_de_protocole_hors_plage" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", port = 443, protocol = "256" }
    }
  }

  expect_failures = [var.flows]
}

# `-1` (tous protocoles) : AWS ignore les ports, la règle ouvrirait tout.
run "rejette_protocole_moins_un_avec_port" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", port = 443, protocol = "-1" }
    }
  }

  expect_failures = [var.flows]
}

run "rejette_protocole_all_avec_port_range" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["1.2.3.4/32"], to = "a", port_range = { from = 0, to = 65535 }, protocol = "all" }
    }
  }

  expect_failures = [var.flows]
}
