# Garde-fous de la variable `flows` : chaque validation doit rejeter une
# configuration invalide. On vérifie via expect_failures que var.flows échoue.

mock_provider "aws" {}

# v1 : exactement un parmi `port` / `port_range`.
run "rejette_port_et_port_range_ensemble" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", port = 443, port_range = { from = 1, to = 2 } }
    }
  }

  expect_failures = [var.flows]
}

# ports : `port` doit être dans 0-65535.
run "rejette_port_superieur_a_65535" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", port = 70000 }
    }
  }

  expect_failures = [var.flows]
}

run "rejette_port_negatif" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", port = -1 }
    }
  }

  expect_failures = [var.flows]
}

# ports : `port_range` doit vérifier 0 <= from <= to <= 65535.
run "rejette_port_range_inverse" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["1.2.3.4/32"], to = "a", port_range = { from = 500, to = 10 } }
    }
  }

  expect_failures = [var.flows]
}

run "rejette_port_range_hors_plage" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["1.2.3.4/32"], to = "a", port_range = { from = 1000, to = 70000 } }
    }
  }

  expect_failures = [var.flows]
}

run "rejette_port_range_from_negatif" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["1.2.3.4/32"], to = "a", port_range = { from = -1, to = 10 } }
    }
  }

  expect_failures = [var.flows]
}

# v2 : exactement un parmi `from` / `from_cidr` / `from_prefix_list`.
run "rejette_double_source" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", from_cidr = ["1.1.1.1/32"], to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v2 : une liste vide ne compte pas comme une source — `from_cidr = []`.
run "rejette_from_cidr_vide" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from_cidr = [], to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v2 : une liste vide ne compte pas comme une source — `from_prefix_list = []`.
run "rejette_from_prefix_list_vide" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from_prefix_list = [], to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v3 : exactement un parmi `to` / `to_cidr`.
run "rejette_double_destination" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "b", to_cidr = ["3.3.3.3/32"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v3 : une liste vide ne compte pas comme une destination — `to_cidr = []`.
run "rejette_to_cidr_vide" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" }, b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "a", to_cidr = [], port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v7 : chaque entrée de `from_cidr` doit être un CIDR syntaxiquement valide.
run "rejette_from_cidr_sans_masque" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["1.1.1.1"], to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v7 : une seule entrée malformée suffit à rejeter la liste `from_cidr`.
run "rejette_from_cidr_masque_non_numerique" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["2.2.2.2/32", "1.1.1.1/abc"], to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v7 : chaque entrée de `to_cidr` doit être un CIDR syntaxiquement valide.
run "rejette_to_cidr_malforme" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from = "a", to_cidr = ["not-a-cidr"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v7 : les CIDR IPv6 ne sont pas supportés dans `from_cidr`.
run "rejette_from_cidr_ipv6" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["::/0"], to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v7 : les CIDR IPv6 ne sont pas supportés dans `to_cidr`.
run "rejette_to_cidr_ipv6" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from = "a", to_cidr = ["2001:db8::/32"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v4 : `from` doit référencer une ressource existante.
run "rejette_from_inconnu" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { b = { name = "b", type = "ec2" } }
    flows = {
      bad = { from = "ghost", to = "b", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v5 : `to` doit référencer une ressource existante.
run "rejette_to_inconnu" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from = "a", to = "ghost", port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v6 : au moins une extrémité ressource — `from_cidr` + `to_cidr` interdit.
run "rejette_from_cidr_et_to_cidr" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_cidr = ["1.1.1.1/32"], to_cidr = ["3.3.3.3/32"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}

# v6 : au moins une extrémité ressource — `from_prefix_list` + `to_cidr` interdit.
run "rejette_from_prefix_list_et_to_cidr" {
  command = plan

  variables {
    vpc        = "vpc-test"
    ressources = { a = { name = "a", type = "ec2" } }
    flows = {
      bad = { from_prefix_list = ["pl-1234abcd"], to_cidr = ["3.3.3.3/32"], port = 443 }
    }
  }

  expect_failures = [var.flows]
}
