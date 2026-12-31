# Glow with the flow

A Terraform module that turns a readable **flow** declaration into the
`aws_security_group` and `aws_security_group_rule` resources behind it.

Instead of hand-writing and tracking dozens of ingress/egress rules, you
describe *who talks to whom, on which port*. The module derives the security
groups and both directions of every rule for you.

## Model

The module takes two maps:

- **`ressources`** — named logical resources. Each key produces exactly one
  security group, named `<env>-sg-<key>-<type>-infra`.
- **`flows`** — named flows between those resources (or from/to CIDR ranges or
  managed prefix lists).

A flow has a **source**, a **destination** and a **port**:

| Part        | Options (exactly one)                                    |
| ----------- | -------------------------------------------------------- |
| Source      | `from` (a resource key), `from_cidr`, `from_prefix_list` |
| Destination | `to` (a resource key), `to_cidr`                         |
| Port        | `port` (single), or `port_range = { from, to }`          |
| Protocol    | `protocol` (optional, defaults to `tcp`): `tcp`, `udp`, `icmp`, `icmpv6` or an IANA protocol number (`0`-`255`) |

How sources and destinations map to rules:

- `from` + `to` — **bidirectional**: an ingress rule on the destination *and* an
  egress rule on the source.
- `from_cidr` + `to` — an ingress rule on the destination, allowing the CIDRs.
- `from_prefix_list` + `to` — an ingress rule on the destination, allowing the
  managed prefix lists.
- `from` + `to_cidr` — an egress rule on the source, towards the CIDRs.

Every flow must have at least one **resource** endpoint (`from` or `to`): a flow
between two external endpoints (e.g. `from_cidr` + `to_cidr`) has no security
group to carry the rule and is rejected.

These constraints are enforced by variable `validation` blocks: an ambiguous flow
(no source, two sources, both `port` and `port_range`, external→external…), a
port outside 0-65535, a `port_range` with `from > to`, or a flow
referencing an unknown resource is rejected at plan time, never silently "fixed".

`protocol` is validated at plan time too: an unknown value (a typo such as
`tpc`) is rejected. `-1` / `all` (all protocols) are rejected as well: every flow
carries a port, and the EC2 API ignores ports for that protocol, so the rule
would open every port.

`from_cidr` and `to_cidr` entries must be valid IPv4 CIDR blocks (`1.1.1.1/32`,
not `1.1.1.1`). IPv6 CIDRs are not supported and are rejected the same way.

Two flows must not resolve to the same AWS rule (same security group, same
source or destination, same protocol, same ports), for instance `port = 6379`
and `port_range = { from = 6379, to = 6379 }` between the same two resources.
AWS creates one rule per CIDR or prefix list, so sharing a single CIDR with the
same port and protocol is enough. Such duplicates are rejected at plan time
(AWS would refuse them at apply with `InvalidPermission.Duplicate`); flows that
merely overlap (different port ranges, different protocols) are accepted.

## Usage

```hcl
module "glow-with-the-flow" {
  source = "<module-source>"

  vpc = "vpc-XXX"

  ressources = {
    lb    = { name = "load-balancer", type = "nlb" }
    app   = { name = "application", type = "ec2" }
    cache = { name = "cache", type = "ec2" }
  }

  flows = {
    # Resource to resource — creates ingress + egress
    lb_to_app_https   = { from = "lb", to = "app", port = 443 }
    app_to_cache_6379 = { from = "app", to = "cache", port = 6379 }

    # Allow a set of CIDRs to reach a resource
    clients_to_lb_https = { from_cidr = ["1.1.1.1/32", "2.2.2.2/32"], to = "lb", port = 443 }

    # Allow a resource to reach an external CIDR
    app_to_external_https = { from = "app", to_cidr = ["3.3.3.3/32"], port = 443 }

    # Allow a managed prefix list to reach a resource
    cdn_to_lb_https = { from_prefix_list = ["pl-1234abcd"], to = "lb", port = 443 }

    # Non-TCP protocol
    clients_to_app_dns = { from_cidr = ["0.0.0.0/0"], to = "app", port = 53, protocol = "udp" }

    # Port range
    clients_to_app_pasv = { from_cidr = ["0.0.0.0/0"], to = "app", port_range = { from = 10000, to = 10100 } }
  }
}
```

## Inputs

| Name         | Description                                          | Type                                        | Default | Required |
| ------------ | ---------------------------------------------------- | ------------------------------------------- | ------- | :------: |
| `vpc`        | VPC the security groups are created in.              | `string`                                    | —       |   yes    |
| `ressources` | Logical resources; one security group per key.       | `map(object({ name, type }))`               | —       |   yes    |
| `flows`      | Flows between resources / CIDRs / prefix lists.       | `map(object({ ... }))`                       | —       |   yes    |
| `env`        | Environment prefix used in resource names.           | `string`                                    | `"dev"` |    no    |

Each `flows` entry accepts:

| Field              | Type                          | Notes                                  |
| ------------------ | ----------------------------- | -------------------------------------- |
| `from`             | `string`                      | source resource key                    |
| `from_cidr`        | `list(string)`                | source IPv4 CIDR blocks                |
| `from_prefix_list` | `list(string)`                | source managed prefix list IDs         |
| `to`               | `string`                      | destination resource key               |
| `to_cidr`          | `list(string)`                | destination IPv4 CIDR blocks           |
| `port`             | `number`                      | single port                            |
| `port_range`       | `object({ from, to })`        | port range                             |
| `protocol`         | `string`                      | `tcp` (default), `udp`, `icmp`, `icmpv6` or an IANA protocol number `0`-`255` |

## Outputs

| Name         | Description                                                      |
| ------------ | --------------------------------------------------------------- |
| `ressources` | Map of the created `aws_security_group` resources, by key.      |

## Resources

- `aws_security_group.ressources` — one per `ressources` entry
- `aws_security_group_rule.flows_ingress` / `flows_egress` — resource-to-resource flows
- `aws_security_group_rule.flows_ingress_cidr` / `flows_egress_cidr` — CIDR flows
- `aws_security_group_rule.ingress_from_prefix_list` — prefix-list flows

## Requirements

| Name      | Version    |
| --------- | ---------- |
| terraform | >= 1.9.0   |
| aws       | ~> 6.0     |

## Testing

The module ships native `terraform test` unit tests under `tests/`, using a
mocked AWS provider (no credentials, no API calls):

```bash
terraform init -backend=false
terraform test
```

See [`tests/README.md`](tests/README.md) for the test layout and conventions.
