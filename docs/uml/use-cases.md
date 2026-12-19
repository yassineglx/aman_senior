# Aman Senior — UML Use Case Diagram (`DOCS-00` Supervisor Validation)

```mermaid
flowchart LR
    Senior(["👴 Personne Âgée (Senior)"])
    Proche(["👨‍👩‍👧 Proche Aidant"])
    Admin(["🛡️ Administrateur Technique"])

    subgraph M1["Module 1 : Identité, Appairage & Consentement CNDP"]
        UC1["S'authentifier par PIN / QR (4 étapes)"]
        UC2["Gérer l'appairage mutuel (max 5 proches)"]
        UC3["Régler les 7 permissions + rang d'escalade"]
        UC4["Exporter ou supprimer/anonymiser ses données (CNDP 09-08)"]
        UC5["Valider la réinitialisation du PIN Senior (RF-1.5)"]
    end

    subgraph M2["Module 2 : Médicaments, Prises & Rendez-vous"]
        UC6["Recevoir un rappel local hors-ligne (<30s)"]
        UC7["Confirmer 'Pris' ou 'Reporter 10 min' (max 2)"]
        UC8["Gérer le planning & résoudre les conflits LWW (RF-2.6)"]
    end

    subgraph M3["Module 3 : Suivi Quotidien & Escalade"]
        UC9["Confirmer 'Je vais bien' en 1 appui (+ Annuler 10s)"]
        UC10["Activer le Mode Pause (voyage/hospitalisation)"]
        UC11["Accuser réception 'Je l'appelle' & clore l'alerte"]
    end

    subgraph M4["Module 4 : Assistance, SOS & Voix"]
        UC12["Appeler en 1 geste (Tél / WhatsApp) ou demander de l'aide"]
        UC13["Déclencher le bouton SOS urgent (non médical)"]
        UC14["Utiliser l'assistant vocal hors-ligne (FR / AR / Darija)"]
        UC15["Prendre en charge 'Je m'en occupe'"]
    end

    subgraph M56["Modules 5 & 6 : Tableau de Bord & Administration"]
        UC16["Consulter le statut filtré côté serveur & anneau 98%"]
        UC17["Superviser l'état système, livraisons & bloquer abus (zéro accès personnel)"]
    end

    Senior --> UC1 & UC2 & UC3 & UC4 & UC6 & UC7 & UC8 & UC9 & UC10 & UC12 & UC13 & UC14
    Proche --> UC2 & UC4 & UC5 & UC8 & UC10 & UC11 & UC15 & UC16
    Admin --> UC17
```
