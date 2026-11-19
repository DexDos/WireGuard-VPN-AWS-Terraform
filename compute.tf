# Обираємо найбільш актуальну версію Ubuntu LTS 26
# Можна було б обрати і 24 версію

# Requesting SSM ONLY if custom_ami_id isn't set
data "aws_ssm_parameter" "ubuntu_ami" {
  count = var.custom_ami_id == "" ? 1 : 0
  name  = "/aws/service/canonical/ubuntu/server/${var.ubuntu_version}/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

locals {
  # Если задан custom_ami_id — берем его, иначе берем динамический из SSM
  selected_ami = var.custom_ami_id != "" ? var.custom_ami_id : data.aws_ssm_parameter.ubuntu_ami[0].value
}

resource "aws_key_pair" "vpn_key" {
  key_name   = "wireguard-lab-key"
  public_key = file("${path.module}/vpn-key.pub")
}

resource "aws_instance" "vpn_server" {
  ami                    = local.selected_ami
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public_subnet.id
  vpc_security_group_ids = [aws_security_group.vpn_sg.id]
  key_name               = aws_key_pair.vpn_key.key_name

  # Передємо скрипт для інстанціювання Infrastructure as Code
  user_data = replace(file("${path.module}/user_data.sh"), "\r\n", "\n")

  # Вимагаємо IMDSv2 для безпеки
  metadata_options {
    http_tokens = "required"
  }

  tags = {
    Name = "WireGuard-Server-${var.ubuntu_version}"
  }
}

output "vpn_server_ip" {
  description = "Public IP of VPN server"
  value       = aws_instance.vpn_server.public_ip
}