extends Node
## Solana wallet access for the web build (chain lane). The foundation is a stub with the
## final surface, so screens can be built against it before the wallet bridge exists.

signal connected(public_key: String)
signal disconnected()

var public_key: String = ""


func is_available() -> bool:
	return OS.has_feature("web")


func is_connected_to_wallet() -> bool:
	return not public_key.is_empty()


## Asks the browser wallet to connect. Emits `connected` with the base58 public key.
func connect_wallet() -> void:
	push_warning("Wallet.connect_wallet: not implemented yet (chain lane)")


## Signs and sends a base64 transaction built by the server. Returns the signature, or "".
func sign_and_send(_transaction_base64: String) -> String:
	push_warning("Wallet.sign_and_send: not implemented yet (chain lane)")
	return ""
