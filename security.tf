resource "aws_security_group" "vpn_sg" {
  name        = "wireguard-sg"
  description = "Allow WireGuard and SSH"
  vpc_id      = aws_vpc.vpn_vpc.id

  # Порт WireGuard
  ingress {
    description = "WireGuard UDP"
    from_port   = 51820
    to_port     = 51820
    protocol    = "udp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Порт SSH 
  #     Кращою практикою є визначення конкретної IP чи пулу IP-адрес
  #     Також, з метою обфускації часто SSH порт визначають нетиповим (не 22, а, скажімо 5821)
  #     Але, оскільки ми засвідчуємо класичні принципи, залишимо все за замовчуванням.
  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  # Дозволяємо вихідний трафік у повному обсязі
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "wireguard-sg"
  }
}