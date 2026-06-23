// ============================================================================
//  Copilot CLI Infra Ops HOL — Module 2 reference IaC (instructor backup)
// ----------------------------------------------------------------------------
//  In the lab, GitHub Copilot CLI GENERATES this file live from natural language.
//  This committed copy is the verified fallback if a live generation goes wrong.
//
//  Scope:      resource group (deploy with: az deployment group create)
//  Security:   secure-by-default — Storage public network DISABLED,
//              VM has NO public IP, NSG keeps default deny-inbound-from-internet,
//              SSH key auth only (no passwords), HTTPS-only + TLS1.2.
//  Cost:       Standard_B1s VM + Standard_LRS disk/storage = a few cents/hour.
//  Cleanup:    delete the whole resource group (see cleanup.sh).
// ============================================================================

@description('Azure region. Defaults to the resource group location.')
param location string = resourceGroup().location

@description('Short prefix used to name resources (lowercase letters/numbers).')
@minLength(3)
@maxLength(11)
param namePrefix string = 'cplab'

@description('Linux admin username for the VM (no password is set; SSH key only).')
param adminUsername string = 'azureuser'

@description('SSH PUBLIC key (e.g. contents of ~/.ssh/copilotlab.pub). Required.')
@secure()
param adminPublicKey string

@description('VM size. Keep small/cheap for the lab.')
param vmSize string = 'Standard_B1s'

@description('Tags applied to every resource so the lab estate is easy to find/clean.')
param tags object = {
  lab: 'copilot-cli-infra-ops'
  owner: adminUsername
  autoshutdown: 'true'
}

// Storage account names must be globally unique, 3-24 chars, lowercase+digits.
var storageName = toLower('${namePrefix}${uniqueString(resourceGroup().id)}')
var vnetName = '${namePrefix}-vnet'
var subnetName = 'workload'
var nsgName = '${namePrefix}-nsg'
var nicName = '${namePrefix}-nic'
var vmName = '${namePrefix}-vm'

// --- Network security group: rely on default rules (DenyAllInbound from internet) ---
resource nsg 'Microsoft.Network/networkSecurityGroups@2023-11-01' = {
  name: nsgName
  location: location
  tags: tags
  properties: {
    // No custom inbound allow rules => no public exposure by design.
    securityRules: []
  }
}

// --- Virtual network with a single workload subnet ---
resource vnet 'Microsoft.Network/virtualNetworks@2023-11-01' = {
  name: vnetName
  location: location
  tags: tags
  properties: {
    addressSpace: {
      addressPrefixes: [ '10.42.0.0/24' ]
    }
    subnets: [
      {
        name: subnetName
        properties: {
          addressPrefix: '10.42.0.0/26'
          networkSecurityGroup: { id: nsg.id }
        }
      }
    ]
  }
}

// --- NIC with a private IP only (no public IP attached) ---
resource nic 'Microsoft.Network/networkInterfaces@2023-11-01' = {
  name: nicName
  location: location
  tags: tags
  properties: {
    ipConfigurations: [
      {
        name: 'ipconfig1'
        properties: {
          privateIPAllocationMethod: 'Dynamic'
          subnet: { id: '${vnet.id}/subnets/${subnetName}' }
        }
      }
    ]
  }
}

// --- Small Linux VM: a managed target for tagging / auto-shutdown / diagnostics ---
resource vm 'Microsoft.Compute/virtualMachines@2024-07-01' = {
  name: vmName
  location: location
  tags: tags
  properties: {
    hardwareProfile: { vmSize: vmSize }
    osProfile: {
      computerName: vmName
      adminUsername: adminUsername
      linuxConfiguration: {
        disablePasswordAuthentication: true
        ssh: {
          publicKeys: [
            {
              path: '/home/${adminUsername}/.ssh/authorized_keys'
              keyData: adminPublicKey
            }
          ]
        }
      }
    }
    storageProfile: {
      imageReference: {
        publisher: 'Canonical'
        offer: '0001-com-ubuntu-server-jammy'
        sku: '22_04-lts-gen2'
        version: 'latest'
      }
      osDisk: {
        createOption: 'FromImage'
        managedDisk: { storageAccountType: 'Standard_LRS' }
      }
    }
    networkProfile: {
      networkInterfaces: [ { id: nic.id } ]
    }
  }
}

// --- Storage account: secure-by-default (no public network, no public blobs) ---
resource storage 'Microsoft.Storage/storageAccounts@2023-05-01' = {
  name: storageName
  location: location
  tags: tags
  sku: { name: 'Standard_LRS' }
  kind: 'StorageV2'
  properties: {
    accessTier: 'Hot'
    minimumTlsVersion: 'TLS1_2'
    supportsHttpsTrafficOnly: true
    allowBlobPublicAccess: false
    publicNetworkAccess: 'Disabled'
    networkAcls: {
      defaultAction: 'Deny'
      bypass: 'AzureServices'
    }
  }
}

output vnetId string = vnet.id
output vmName string = vm.name
output storageAccountName string = storage.name
output note string = 'Secure-by-default: storage public access disabled, VM has no public IP.'
