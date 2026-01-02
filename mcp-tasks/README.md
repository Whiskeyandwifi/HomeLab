# Proxmox MCP Task Definitions

## Using Proxmox MCP Server with Claude Agents

This directory contains task definitions that can be executed by Claude agents using the Proxmox MCP (Model Context Protocol) server for automated cluster configuration.

---

## What is Proxmox MCP?

The Proxmox MCP server provides a standardized interface for AI agents (like Claude) to interact with Proxmox VE clusters via the Proxmox API. Instead of manually running shell scripts via SSH, agents can execute tasks programmatically through MCP tool calls.

---

## Prerequisites

Before using MCP tasks:

1. **Proxmox MCP Server Installed**: Ensure the Proxmox MCP server is configured and running
2. **API Access**: Verify Claude agent has API credentials for Proxmox nodes
3. **Network Connectivity**: Ensure agent can reach Proxmox management IPs (10.0.10.11-13)
4. **SSH Access**: Some tasks may require SSH fallback for operations not available via API

---

## Task Execution Order

Execute tasks in this order for Phase 1 implementation:

1. **task-01-network.json**: Configure VLANs and network interfaces
2. **task-02-storage.json**: Create ZFS pools on all nodes
3. **task-03-cluster.json**: Initialize cluster and join nodes
4. **task-04-replication.json**: Set up ZFS replication jobs

---

## Task File Format

Each task file is a JSON document with the following structure:

```json
{
  "task_name": "Descriptive name",
  "description": "What this task does",
  "target_nodes": ["pve1", "pve2", "pve3"],
  "execution_mode": "sequential | parallel",
  "prerequisites": ["Previous task dependencies"],
  "operations": [
    {
      "type": "api | ssh | validation",
      "endpoint": "Proxmox API endpoint",
      "method": "GET | POST | PUT | DELETE",
      "params": { },
      "script": "Shell script for SSH execution",
      "validation": "Command to verify success"
    }
  ],
  "success_criteria": ["Conditions for task completion"],
  "rollback": ["Steps to undo changes if task fails"]
}
```

---

## Task Definitions

### Task 1: Network Configuration

**File**: `task-01-network.json`

**Purpose**: Configure VLAN-aware bridges and assign IP addresses

**Execution**:
- SSH-based (Proxmox API doesn't fully support network reconfiguration)
- Runs `scripts/02-network-reconfigure.sh` on each node
- Validates connectivity after configuration

**Human Approval**: Recommended (network changes can disconnect access)

---

### Task 2: Storage Setup

**File**: `task-02-storage.json`

**Purpose**: Create ZFS pools on 900GB partitions

**Execution**:
- Hybrid: SSH for pool creation, API for Proxmox storage registration
- Runs `scripts/03-zfs-pool-create.sh` on each node
- Registers pool via `POST /api2/json/storage`

**Human Approval**: Required (creates ZFS pool, potential data loss)

---

### Task 3: Cluster Creation

**File**: `task-03-cluster.json`

**Purpose**: Initialize cluster on pve1, join pve2 and pve3

**Execution**:
- Hybrid: SSH for cluster operations, API for verification
- pve1: Run `scripts/04-cluster-init.sh`
- pve2, pve3: Run `scripts/05-cluster-join.sh`
- Configure HA group via `scripts/06-ha-config.sh`

**Human Approval**: Required (cluster creation is irreversible without destroying cluster)

---

### Task 4: Replication Configuration

**File**: `task-04-replication.json`

**Purpose**: Set up ZFS replication jobs between all node pairs

**Execution**:
- API-based: Use `POST /api2/json/cluster/replication`
- Creates bidirectional replication jobs
- Schedule: `*/1` (every 1 minute)

**Human Approval**: Optional (non-destructive)

---

## Using Tasks with Claude Agents

### Example: Network Configuration Task

```markdown
User: "Execute task-01-network.json to configure the cluster network"

Claude Agent:
1. Reads task-01-network.json
2. Parses operations and prerequisites
3. Requests human approval for network changes
4. Executes operations via Proxmox MCP:
   - SSH to pve1: ./scripts/02-network-reconfigure.sh
   - SSH to pve2: ./scripts/02-network-reconfigure.sh
   - SSH to pve3: ./scripts/02-network-reconfigure.sh
5. Validates network connectivity
6. Reports success or failure
```

### Example: Storage Setup Task

```markdown
User: "Execute task-02-storage.json"

Claude Agent:
1. Reads task-02-storage.json
2. Checks prerequisites (network must be configured)
3. Requests human approval (ZFS pool creation)
4. Executes operations:
   - SSH to pve1: ./scripts/03-zfs-pool-create.sh
   - API to pve1: POST /api2/json/storage (register pool)
   - Repeat for pve2, pve3
5. Validates ZFS pool health
6. Reports status
```

---

## Task Validation

After each task, the agent should verify:

1. **Network Task**:
   - All VLAN interfaces are UP
   - Nodes can ping each other on all VLANs
   - Gateway is reachable

2. **Storage Task**:
   - ZFS pool status: ONLINE
   - Proxmox storage registered
   - Pool visible in `pvesm status`

3. **Cluster Task**:
   - Quorum: 3/3
   - All nodes visible in `pvecm nodes`
   - Corosync links active

4. **Replication Task**:
   - Replication jobs created
   - Jobs status: OK or SYNCING
   - Test replication completes

---

## Fallback to Manual Execution

If MCP execution fails, tasks can be run manually:

```bash
# SSH to each node
ssh root@pve1

# Navigate to project directory
cd /root/proxmox-cluster

# Execute scripts in order
./scripts/02-network-reconfigure.sh
./scripts/03-zfs-pool-create.sh
./scripts/04-cluster-init.sh  # pve1 only
./scripts/05-cluster-join.sh   # pve2, pve3 only
./scripts/06-ha-config.sh
./scripts/07-replication-setup.sh
```

---

## Security Considerations

### API Access

- Use API tokens with limited scope
- Never store credentials in task files (use environment variables)
- Rotate API tokens regularly

### SSH Access

- Use SSH keys, not passwords
- Restrict SSH access to management VLAN (10.0.10.0/24)
- Consider using Tailscale/Twingate for remote access

---

## Error Handling

If a task fails:

1. **Review Logs**: Check Proxmox logs and task output
2. **Validate Prerequisites**: Ensure previous tasks completed successfully
3. **Check Network**: Verify connectivity to target nodes
4. **Rollback**: Use rollback steps defined in task file
5. **Manual Intervention**: Fall back to manual script execution if needed

---

## Future Enhancements

- **Idempotency**: Tasks should be safely re-runnable
- **Dry-Run Mode**: Preview changes before execution
- **Progress Tracking**: Real-time status updates during long operations
- **Automated Rollback**: Automatic rollback on failure

---

## Support

For issues with MCP tasks:

1. Verify Proxmox MCP server is running
2. Check API connectivity: `curl -k https://10.0.10.11:8006/api2/json/version`
3. Review task logs and Proxmox logs
4. Fall back to manual script execution
5. Consult Proxmox MCP documentation

---

## Task Definition Reference

### Required Fields

- `task_name`: Human-readable task name
- `description`: What the task accomplishes
- `target_nodes`: Nodes where task executes (["pve1"] or ["pve1", "pve2", "pve3"])
- `operations`: List of operations to perform

### Optional Fields

- `prerequisites`: Tasks that must complete first
- `execution_mode`: "sequential" (default) or "parallel"
- `requires_approval`: true (default for destructive operations)
- `success_criteria`: Conditions for validation
- `rollback`: Undo steps if task fails

---

## Conclusion

MCP task definitions enable Claude agents to automate Proxmox cluster setup with human oversight at critical decision points. This approach combines the speed of automation with the safety of human review.

For manual execution, use the scripts in `../scripts/` directory directly.
