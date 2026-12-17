moved {
  from = random_password.db
  to   = module.database_vm.random_password.db
}
moved {
  from = aws_instance.db
  to   = module.database_vm.aws_instance.db
}
moved {
  from = aws_security_group.db
  to   = module.database_vm.aws_security_group.db
}
moved {
  from = aws_vpc_security_group_egress_rule.db_all_out
  to   = module.database_vm.aws_vpc_security_group_egress_rule.db_all_out
}
moved {
  from = aws_iam_role.db_vm
  to   = module.database_vm.aws_iam_role.db_vm
}
moved {
  from = aws_iam_role_policy_attachment.db_vm_ssm
  to   = module.database_vm.aws_iam_role_policy_attachment.db_vm_ssm
}
moved {
  from = aws_iam_instance_profile.db_vm
  to   = module.database_vm.aws_iam_instance_profile.db_vm
}
moved {
  from = aws_iam_role_policy.db_vm_backup_read
  to   = module.database_vm.aws_iam_role_policy.db_vm_backup_read
}