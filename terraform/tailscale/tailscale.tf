resource "tailscale_acl" "as_json" {
  acl = jsonencode({
    tagOwners : {
      "tag:server" : [],
      "tag:k8s-operator" : [],
      "tag:k8s" : ["tag:k8s-operator"],
      "tag:zpyo-deploy" : [],
      "tag:zpyo-host" : [],
      "tag:workstation" : ["group:admin"],
      "tag:agent-host" : [],
      "tag:agent-device" : [],
    }
    hosts : {
      "dongodb-mac-mini" : "100.117.17.121",
    }
    groups : {
      "group:admin" : var.tailscale_admins
    }
    ssh : [
      {
        action : "check"
        src : ["autogroup:member"]
        dst : ["autogroup:self"]
        users : ["autogroup:nonroot", "root"]
      },
      {
        action : "check"
        src : ["group:admin"]
        dst : ["tag:server", "tag:zpyo-host", "tag:workstation"]
        users : ["autogroup:nonroot", "root"]
      },
      {
        action : "accept"
        src : ["tag:zpyo-deploy"]
        dst : ["tag:zpyo-host"]
        users : ["zpyo-deploy"]
      }
    ]
    grants : [
      {
        src : ["autogroup:member"]
        dst : ["*"]
        ip : ["*"]
      },
      {
        src : ["tag:server", "tag:k8s-operator", "tag:k8s"]
        dst : ["tag:server", "tag:k8s-operator", "tag:k8s"]
        ip : ["*"]
      },
      {
        src : ["tag:server"]
        dst : ["10.200.0.1/32"]
        ip : ["tcp:6443"]
      },
      {
        src : ["tag:k8s"]
        dst : ["dongodb-mac-mini"]
        ip : ["tcp:18000", "tcp:9199"]
      },
      {
        src : ["tag:zpyo-deploy"]
        dst : ["tag:zpyo-host"]
        ip : ["tcp:22"]
      },
      {
        src : ["group:admin"]
        dst : ["tag:k8s-operator"]
        ip : ["tcp:443"]
        app : {
          "tailscale.com/cap/kubernetes" : [{
            impersonate : {
              groups : ["system:masters"]
            }
          }]
        }
      },
      {
        src : ["tag:agent-host"]
        dst : ["tag:agent-device"]
        ip : ["tcp:32768-60999"]
      },
    ]
    tests : [
      {
        src : "tag:zpyo-deploy"
        proto : "tcp"
        accept : ["tag:zpyo-host:22"]
        deny : ["tag:zpyo-host:80", "tag:zpyo-host:443", "tag:k8s-operator:6443"]
      },
      {
        src : "tag:zpyo-deploy"
        proto : "udp"
        deny : ["tag:zpyo-host:22"]
      },
      {
        src : "group:admin"
        proto : "tcp"
        accept : ["tag:k8s-operator:443"]
      },
      {
        src : "kyokuping@github"
        proto : "tcp"
        accept : ["tag:k8s:80", "tag:server:22"]
      },
      {
        src : "tag:k8s"
        proto : "tcp"
        accept : ["dongodb-mac-mini:18000", "dongodb-mac-mini:9199"]
      },
      {
        src : "tag:agent-host"
        proto : "tcp"
        accept : ["tag:agent-device:32768", "tag:agent-device:60999"]
        deny : ["tag:agent-device:22", "tag:agent-device:32767", "tag:agent-device:61000"]
      },
      {
        src : "tag:agent-host"
        proto : "udp"
        deny : ["tag:agent-device:32768"]
      },
      {
        src : "tag:agent-device"
        proto : "tcp"
        deny : ["tag:agent-host:32768"]
      }
    ]
    sshTests : [
      {
        src : "tag:zpyo-deploy"
        dst : ["tag:zpyo-host"]
        accept : ["zpyo-deploy"]
        deny : ["root", "zpyo"]
      }
    ]
  })
}

data "tailscale_device" "workstation" {
  hostname = var.tailscale_workstation_hostname
}

resource "tailscale_device_tags" "workstation" {
  device_id = data.tailscale_device.workstation.id
  tags      = ["tag:server", "tag:workstation"]
}

resource "tailscale_device_key" "workstation" {
  device_id           = data.tailscale_device.workstation.id
  key_expiry_disabled = true
}
