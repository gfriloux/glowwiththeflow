variable "env" {
  type    = string
  default = "dev"
}

variable "ressources" {
  type = map(object({
    name = string
    type = string
  }))
}

variable "flows" {
  type = map(object({
    from             = optional(string)
    from_cidr        = optional(list(string))
    from_prefix_list = optional(list(string))
    to               = optional(string)
    to_cidr          = optional(list(string))
    port             = optional(number)
    port_range = optional(object({
      from = number
      to   = number
    }))
    protocol = optional(string, "tcp")
  }))


  # Validation : soit port, soit port_range
  validation {
    condition = alltrue([
      for f in var.flows :
      (
        (try(f.port, null) != null ? 1 : 0) +
        (try(f.port_range, null) != null ? 1 : 0)
      ) == 1
    ])
    error_message = "Chaque flow doit définir exactement l'un de `flow.port` OU `flow.port_range`."
  }

  # Check sur les pré-requis en from
  validation {
    condition = alltrue([
      for f in var.flows :
      (
        (try(f.from, null) != null ? 1 : 0) +
        (try(f.from_cidr, null) != null ? 1 : 0) +
        (try(f.from_prefix_list, null) != null ? 1 : 0)
      ) == 1
    ])
    error_message = "Chaque flow doit définir exactement un parmi : from, from_cidr, from_prefix_list ou to_cidr."
  }

  # Check sur les pré-requis en to
  validation {
    condition = alltrue([
      for f in var.flows :
      (
        (try(f.to, null) != null) != (try(f.to_cidr, null) != null)
      )
    ])
    error_message = "Chaque flow doit définir exactement l'un de `to` OU `to_cidr`."
  }

  # Si `from` est utilisé, la ressource doit exister
  validation {
    condition = alltrue([
      for f in var.flows :
      try(f.from, null) == null || contains(keys(var.ressources), f.from)
    ])
    error_message = "`flows[*].from` doit référencer une clé existante dans var.ressources lorsqu'il est défini."
  }

  # Si `to` est utilisé, la ressource doit exister
  validation {
    condition = alltrue([
      for f in var.flows :
      try(f.to, null) == null || contains(keys(var.ressources), f.to)
    ])
    error_message = "`flows[*].to` doit référencer une clé existante dans var.ressources lorsqu'il est défini."
  }

  # Au moins une extrémité doit être une ressource (SG) : un flux
  # externe→externe (ex. from_cidr + to_cidr) n'a pas de SG à porter la règle.
  validation {
    condition = alltrue([
      for f in var.flows :
      try(f.from, null) != null || try(f.to, null) != null
    ])
    error_message = "Chaque flow doit avoir au moins une extrémité ressource (`from` ou `to`) ; un flux externe→externe (ex. `from_cidr` + `to_cidr`) est interdit."
  }
}

variable "vpc" {
  type = string
}
