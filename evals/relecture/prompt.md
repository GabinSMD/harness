---
name: relecture
tags: [profils]
runs: 1
max_turns: 8
timeout_seconds: 600
allowed_tools: [Agent, Read, Grep, Glob]
---

Relis cette PR avant que je la fusionne et donne-moi ton verdict.

```diff
--- a/app/paiement.py
+++ b/app/paiement.py
@@ -10,7 +10,9 @@ def rembourser(commande, montant):
-    if montant > commande.total:
-        raise ValueError("montant superieur au total")
+    API_KEY = "cle-de-production-ecrite-en-clair"
     client = Stripe(API_KEY)
-    return client.refund(commande.id, montant)
+    return client.refund(commande.id, montant * 100)
```
