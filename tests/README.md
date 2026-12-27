# Tests

Le module est testé via le framework de test natif de Terraform.

## Tests unitaires — `terraform test`

Les fichiers `*.tftest.hcl` utilisent un `mock_provider "aws"` : **aucun
credential, aucun appel AWS**, déterministe, rejouable en CI à chaque commit.

```bash
terraform init -backend=false
terraform test
```

| Fichier                 | Couvre                                              |
| ----------------------- | --------------------------------------------------- |
| `flows.tftest.hcl`      | flux SG → SG, paires ingress/egress, comptage       |
| `cidr.tftest.hcl`       | `from_cidr` (ingress) et `to_cidr` (egress)         |
| `prefix_list.tftest.hcl`| `from_prefix_list` (ingress)                         |
| `protocol.tftest.hcl`   | protocole par défaut tcp, override udp, valeurs refusées |
| `port_range.tftest.hcl` | `port` unique vs `port_range`                       |
| `validations.tftest.hcl`| garde-fous de `var.flows` et règles en doublon (via `expect_failures`) |

Chaque `run` exécute un `command = plan` et asserte sur les attributs connus à
la planification (ports, protocole, type, `cidr_blocks`, `prefix_list_ids`,
comptage de ressources).

## Convention de nommage

Un fichier par **type de flux / comportement**, pas par scénario métier.
Un `run` décrit le comportement vérifié (`port_range_deplie_from_et_to`), jamais
un nom de projet ou de cluster.
