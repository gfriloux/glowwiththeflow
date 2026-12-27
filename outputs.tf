output "ressources" {
  value = aws_security_group.ressources

  # Deux flows (ou deux entrées d'un même flow) ne doivent pas produire la même
  # règle AWS : le plan passerait, l'apply échouerait.
  precondition {
    condition     = length(local.flows_duplicate_rules) == 0
    error_message = "Des flows de `var.flows` produisent la même règle AWS, ce qui échouerait à l'apply avec `InvalidPermission.Duplicate`. Règle « source -> destination protocole ports » (flows concernés) : ${join(" ; ", local.flows_duplicate_rules)}."
  }
}
