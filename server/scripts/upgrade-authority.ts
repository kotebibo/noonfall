// Handing the program's upgrade authority to a Squads multisig (T-151, ROADMAP decision 4). The
// new authority is the multisig's vault, an address that never signs here, so the Solana CLI is
// told to skip the new authority's signer check; the current upgrade authority (the deployer's
// keypair) signs. After it, an upgrade is a Squads proposal the members approve, never a single key.

/** The `solana program set-upgrade-authority` arguments that move the program to the multisig. */
export function setUpgradeAuthorityArgs(programId: string, multisigVault: string, keypair: string, url: string): string[] {
  if (programId === multisigVault) throw new Error("the upgrade authority cannot be the program itself");
  return [
    "program", "set-upgrade-authority", programId,
    "--new-upgrade-authority", multisigVault,
    "--skip-new-upgrade-authority-signer-check",
    "--keypair", keypair, "--upgrade-authority", keypair,
    "--url", url, "--commitment", "confirmed",
  ];
}
