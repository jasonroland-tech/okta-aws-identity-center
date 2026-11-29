# Okta to AWS IAM Identity Center: SAML SSO and SCIM

> **Loom walkthrough (8 min):** _link coming soon_

**Lab 7 of the Lakeview Health identity series.**

**The problem:** Lakeview Health's analysts need to read data in AWS. Creating AWS users and passwords by hand means another set of credentials to steal, access that's never reviewed, and accounts that stay active long after someone leaves.

**What I built:** Okta as the source of truth for AWS access. Users sign in through Okta with SAML, Okta creates and removes them in AWS with SCIM, and an Okta group maps to a least privilege permission set built from my own IAM policy. It all runs on a multi account AWS Organization, with IAM Identity Center operated from a delegated administrator account.

**Outcome:** no AWS passwords and no long lived access keys. An analyst can read S3 but is denied anything else, and offboarding is one change in Okta that disables the user in AWS automatically.

| | |
| --- | --- |
| **Tools** | Okta, AWS IAM Identity Center, AWS Organizations, IAM policies and permission sets, SAML 2.0, SCIM 2.0, Terraform (stretch) |
| **Skills** | Cloud federation, automated provisioning, least privilege, multi account design, offboarding, account security |
| **Time** | About 1.5 hours |

---

## Architecture

```mermaid
flowchart LR
    U["Analyst"] -- "1. sign in, MFA" --> OK["Okta"]
    OK -- "2. SAML" --> IC
    OK -- "SCIM: create, update,<br/>deactivate users and groups" --> IC
    subgraph Org["AWS Organization"]
        MG["Management account<br/>billing, guardrails<br/>root has MFA"]
        subgraph DA["Identity delegated admin account"]
            IC["IAM Identity Center<br/>us-east-1"]
        end
        subgraph JL["Jason-labs account (workloads)"]
            ROLE["S3-Analyst role<br/>1 hour session"]
        end
    end
    IC -- "3. permission set<br/>for AWS-S3-Analysts" --> ROLE
```

| Okta group | AWS permission set | What it allows | Account | Session |
| --- | --- | --- | --- | --- |
| `AWS-S3-Analysts` | S3-Analyst (custom inline policy) | List buckets and read objects only | Jason-labs | 1 hour |

Identity Center runs from a **delegated administrator account**, the pattern AWS recommends so day to day identity work never touches the management account. The delegated admin also can't grant access to the management account.

---

## Prerequisites

| Need | Details |
| --- | --- |
| Okta org | The org from [Lab 6](https://github.com/jasonroland-tech/okta-terraform-iac), with a test user (Ava) |
| AWS account | On the **Paid plan**, since Free plan accounts can't use AWS Organizations. Credits still apply |
| AWS Organization | Created by **Activate advanced features** in AWS Settings (irreversible) |
| Authenticator app | For root MFA on the management account |
| Email | A plus address for the management account root, such as `you+aws-mgmt@gmail.com` |
| Software | None. Optional: AWS CLI and Terraform for the stretch goal |

## Naming conventions

| Item | Pattern | Example |
| --- | --- | --- |
| Okta groups for AWS | `AWS-<Service>-<Role>s` | `AWS-S3-Analysts` |
| Permission sets | `<Service>-<Role>` | `S3-Analyst` |
| Identity Center instance | Company name | `Lakeview` |
| Accounts | By job: management, identity, workloads | `Jason-labs` holds workloads |

---

## How it works

### 1. Make Okta the identity source for AWS
Switched IAM Identity Center from AWS Builder ID to an **external identity provider** by exchanging SAML metadata with Okta's AWS IAM Identity Center app.

<img src="screenshots/01-identity-source.png" width="850" alt="Identity Center identity source changed to an external identity provider">

### 2. Connect SCIM so Okta manages the users
Okta verified the SCIM endpoint and token, with **create, update and deactivate** turned on, one for each stage of an employee's life.

<img src="screenshots/02a-scim-verified.png" width="850" alt="Okta verified the AWS SCIM connection">

### 3. Push a group from Okta
`AWS-S3-Analysts` was pushed from Okta, and both the group and Ava appeared in AWS, **created by SCIM**. Nobody created anything in AWS by hand.

<img src="screenshots/02-push-groups.png" width="850" alt="Okta push groups: AWS-S3-Analysts active">

<img src="screenshots/03-groups-in-aws.png" width="850" alt="Group in Identity Center created by SCIM">

<img src="screenshots/03b-ava-provisioned.png" width="850" alt="Ava provisioned into AWS by SCIM">

### 4. Write a least privilege permission set
`S3-Analyst` uses my own inline policy ([`docs/s3-analyst-policy.json`](docs/s3-analyst-policy.json)) that only lists buckets and reads objects, with a **1 hour session**.

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "ReadS3Only",
      "Effect": "Allow",
      "Action": [
        "s3:ListAllMyBuckets",
        "s3:GetBucketLocation",
        "s3:ListBucket",
        "s3:GetObject"
      ],
      "Resource": "*"
    }
  ]
}
```

No `Put`, `Delete` or `Create` actions, so anything beyond reading is denied by default.

<img src="screenshots/04-s3-analyst-permission-set.png" width="850" alt="S3-Analyst permission set with inline policy">

### 5. Assign it to one account only
The group gets the permission set in **Jason-labs only**. Each assignment creates a role in that account, so access is granted only where the job happens.

<img src="screenshots/04b-assigned-to-jason-labs.png" width="850" alt="S3-Analyst assigned to Jason-labs only">

### 6. Sign in as Ava and try to break things
From the Okta tile, Ava lands in the console as `S3-Analyst`. Other services show access denied, and creating a bucket fails: **"s3:CreateBucket permission is required."**

<img src="screenshots/05a-ava-console-home.png" width="850" alt="Ava's console home with access denied on other services">

<img src="screenshots/05-ava-create-bucket-denied.png" width="850" alt="Create bucket denied for S3-Analyst">

### 7. Offboard with one change in Okta
Removing Ava from the Okta group removed the AWS tile, and SCIM **disabled her in AWS** automatically.

<img src="screenshots/06a-ava-access-before.png" width="850" alt="Ava's access portal before: Jason-labs, S3-Analyst">

<img src="screenshots/06b-ava-okta-after.png" width="850" alt="Ava's Okta dashboard after: AWS tile gone">

<img src="screenshots/06c-ava-disabled-in-aws.png" width="850" alt="Ava disabled in Identity Center by SCIM">

---

## Results

| Test | Expected | Result |
| --- | --- | --- |
| Federation | Identity source = external identity provider (Okta) | ✅ |
| SCIM | Connection verified; group and user created in AWS by SCIM | ✅ |
| Least privilege | S3-Analyst reads S3 only, 1 hour session, one account | ✅ |
| Deny test | Create bucket denied; other services denied | ✅ |
| Offboarding | Removed in Okta → tile gone → disabled in AWS | ✅ |

---

## Verification checklist

- [x] Root user on the management account has MFA and a zero spend budget exists
- [x] Identity Center runs from the delegated admin account, home Region us-east-1
- [x] Identity source is Okta (external identity provider)
- [x] SCIM verified with create, update and deactivate on
- [x] `AWS-S3-Analysts` and Ava created in AWS by SCIM
- [x] `S3-Analyst` permission set: inline read only policy, 1 hour session
- [x] Assigned to Jason-labs only
- [x] Create bucket denied for Ava
- [x] Removing Ava in Okta disabled her in AWS

---

## Troubleshooting and lessons learned

- **The new AWS sign up needs "advanced features."** New accounts start as a project with a spend limit and no Identity Center. Activating advanced features created the Organization, a management account and the Identity Center delegated admin account. It's irreversible, so I set up root MFA and a budget first.
- **Identity Center lives in one home Region.** It was in us-east-1 while workloads run in us-east-2. Looking in the wrong Region shows an empty "Enable" page.
- **Multi account permissions can be off.** New organization instances may have account access management disabled. Turning on multi account permissions brought back permission sets.
- **Use the IPv4 SCIM endpoint with Okta,** which is what the Okta integration connects over.

---

## Cleanup

Keep the AWS Organization for the AWS track (Labs 15 to 22); advanced features can't be turned off anyway. To remove just this lab:

1. Identity Center > **AWS accounts** > Jason-labs > remove the `AWS-S3-Analysts` assignment.
2. **Permission sets** > delete `S3-Analyst`.
3. Okta > the AWS IAM Identity Center app > **Provisioning** > turn off provisioning, then unassign the group.
4. Identity Center > Settings > Automatic provisioning > delete the SCIM access token.
5. Keep the zero spend budget on.

## What I'd do in production

- **Rotate the SCIM token** before it expires (one year) and track the date.
- **Require MFA** in the Okta sign on policy for the AWS app.
- **SCPs and permission boundaries** as guardrails across accounts (the AWS landing zone project, coming next).
- **Permission sets vs. account access manager:** AWS now also maps users to existing IAM roles per account. I'd use permission sets for standard roles like analyst, where uniform, centrally defined access matters.

Rebuild it yourself: [LAB-GUIDE.md](LAB-GUIDE.md). Stretch goal as code: [`terraform/`](terraform).

---

## Lakeview Health identity lab series

| # | Lab | Focus |
| --- | --- | --- |
| 1 | [active-directory-lab](https://github.com/jasonroland-tech/active-directory-lab) | Active Directory domain in Azure |
| 2 | [hybrid-identity-lab](https://github.com/jasonroland-tech/hybrid-identity-lab) | AD to Entra ID with Cloud Sync |
| 3 | [identity-lifecycle-jml-lab](https://github.com/jasonroland-tech/identity-lifecycle-jml-lab) | Joiner, mover, leaver automation |
| 4 | [entra-conditional-access-lab](https://github.com/jasonroland-tech/entra-conditional-access-lab) | Conditional Access and break glass |
| 5 | [entra-saml-sso-lab](https://github.com/jasonroland-tech/entra-saml-sso-lab) | SAML single sign on |
| 6 | [okta-terraform-iac](https://github.com/jasonroland-tech/okta-terraform-iac) | Okta managed as code with Terraform |
| 7 | **okta-aws-identity-center** (this repo) | Okta SSO and SCIM into AWS |
| 8 | [azure-rbac-policy-lab](https://github.com/jasonroland-tech/azure-rbac-policy-lab) | Azure RBAC, custom roles and Policy |
| 9 | [entra-pim-access-reviews-lab](https://github.com/jasonroland-tech/entra-pim-access-reviews-lab) | Just in time access and access reviews |
| 10 | [okta-identity-audit](https://github.com/jasonroland-tech/okta-identity-audit) | Okta identity audit with Python |
| 11 | [entra-workload-identities-lab](https://github.com/jasonroland-tech/entra-workload-identities-lab) | App registrations, managed identity and consent |
| 12 | [salesforce-access-automation](https://github.com/jasonroland-tech/salesforce-access-automation) | Salesforce provisioning with Okta Workflows (real work) |
| 13 | [okta-wordpress-oidc-migration](https://github.com/jasonroland-tech/okta-wordpress-oidc-migration) | WordPress SSO moved from SAML to OIDC (real work) |
| 14 | [okta-sendgrid-saml-sso](https://github.com/jasonroland-tech/okta-sendgrid-saml-sso) | SendGrid SSO with Okta SAML (real work) |

All names and data are fictional; account IDs, URLs and org details are redacted.
