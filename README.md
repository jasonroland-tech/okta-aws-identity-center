# Okta to AWS IAM Identity Center: SAML SSO and SCIM

> **Loom walkthrough:** _link coming soon_

Okta is the source of truth for who can reach AWS. Users sign in through Okta with SAML, Okta creates and removes them in AWS with SCIM, and an Okta group maps to a least privilege permission set built from my own IAM policy. No one has an AWS password or a long lived access key, and offboarding is one change in Okta.

Built on a multi account AWS Organization with IAM Identity Center run from a **delegated administrator account**, the pattern AWS recommends so day to day identity work never touches the management account.

## What this proves

| Skill | Evidence |
| --- | --- |
| Cloud federation | Okta set as the external identity provider for IAM Identity Center (SAML 2.0) |
| Automated provisioning | SCIM creates users and groups in AWS from Okta; removal in Okta disables the user in AWS |
| Least privilege | Custom permission set with a 1 hour session, assigned to one group in one member account |
| AWS IAM policy | Custom inline policy ([`docs/s3-analyst-policy.json`](docs/s3-analyst-policy.json)) |
| Multi account design | AWS Organization, delegated admin for Identity Center, workloads in a member account |
| Account security | Root MFA on the management account and a zero spend budget on day one |
| Identity as code (stretch) | Permission set and assignment in [`terraform/`](terraform) |

## Design

| Account | Role |
| --- | --- |
| Management account | Organization, billing, guardrails. Root has MFA; nobody works here day to day |
| Identity delegated admin | Runs IAM Identity Center (primary Region us-east-1) and the Okta connection |
| Jason-labs (member) | Workloads. The only account the S3-Analyst permission set is assigned to |

```
User ──SAML──> Okta (MFA) ──> AWS access portal ──> Jason-labs + S3-Analyst role
Okta ──SCIM──> IAM Identity Center (users, groups, deactivation)
```

| Okta group | AWS permission set | What it allows | Account | Session |
| --- | --- | --- | --- | --- |
| `AWS-S3-Analysts` | S3-Analyst (custom inline policy) | List buckets and read objects only | Jason-labs | 1 hour |

## Results

| Test | Expected | Result |
| --- | --- | --- |
| Switch identity source to Okta | External identity provider, Okta metadata loaded | ✅ [screenshot](screenshots/01-identity-source.png) |
| SCIM connection | Okta verifies the AWS endpoint | ✅ [screenshot](screenshots/02a-scim-verified.png) |
| Push group | `AWS-S3-Analysts` Active in Okta, created by SCIM in AWS with Ava | ✅ [Okta](screenshots/02-push-groups.png), [AWS](screenshots/03-groups-in-aws.png), [Ava](screenshots/03b-ava-provisioned.png) |
| Permission set | S3-Analyst, inline policy, 1 hour session | ✅ [screenshot](screenshots/04-s3-analyst-permission-set.png) |
| Assignment | Group assigned to Jason-labs only | ✅ [screenshot](screenshots/04b-assigned-to-jason-labs.png) |
| Ava signs in from the Okta tile | Console as `S3-Analyst/ava.adams`; other services denied | ✅ [screenshot](screenshots/05a-ava-console-home.png) |
| Ava creates an S3 bucket | Denied: `s3:CreateBucket` permission is required | ✅ [screenshot](screenshots/05-ava-create-bucket-denied.png) |
| Offboard: remove Ava from the group in Okta | AWS tile gone, user Disabled in AWS by SCIM | ✅ [before](screenshots/06a-ava-access-before.png), [after](screenshots/06b-ava-okta-after.png), [AWS](screenshots/06c-ava-disabled-in-aws.png) |

## Decisions

- **Delegated admin for Identity Center.** The management account can't be assigned access from the delegated admin, which protects the top of the organization.
- **One account, one group.** Each assignment creates a role in that account, so access is granted only where the job needs it (smaller blast radius).
- **1 hour sessions.** Offboarding blocks new sign ins immediately; a short session limits how long an open one lasts.
- **Permission sets over account access manager.** AWS now also offers account access manager, which maps users to existing IAM roles in each account. Permission sets give uniform, centrally defined access, which fits a standard role like analyst.

## Production notes

- Rotate the SCIM access token before it expires (AWS issues it for one year) and track the date.
- Add SCPs and permission boundaries for guardrails across accounts.
- Require MFA in the Okta sign on policy for the AWS app.

## Run it

See [LAB-GUIDE.md](LAB-GUIDE.md).
