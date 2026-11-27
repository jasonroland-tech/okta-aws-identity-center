# Lab guide: Okta to AWS IAM Identity Center

**Time:** 45 to 60 min. **Cost:** free.
**Skills:** cloud federation (SAML), SCIM provisioning, AWS IAM policy, least privilege permission sets, offboarding, multi account setup.

Uses the Okta org from Lab 1. 📸 = screenshot. Redact account IDs, portal and SAML URLs, your Okta org name and the Identity Store ID.

Written for the **new AWS sign up experience** (accounts arrive as a "project" in AWS Settings with a spend limit). If your account shows the classic console only, skip Step 2 and enable Identity Center with AWS Organizations directly.

## Before you start

- [ ] **Okta org from Lab 1** (Integrator Free Plan, with Ava in it). Not your employer's Okta.
- [ ] **AWS account** on the **Paid plan** (Free plan accounts can't use AWS Organizations). Credits still apply.
- [ ] **Authenticator app** for root MFA.
- [ ] A personal email with plus addressing for the management account root (for example `you+aws-mgmt@gmail.com`).

**Software:** none. *Optional stretch:* AWS CLI and Terraform.

## Part 1: AWS organization (15 min)

**1. Spend limit.** AWS Settings > Billing: set the $20 monthly spend limit for now (it goes away in Step 2 and a budget replaces it).

**2. Turn on advanced features.** AWS Settings > Projects > **Activate advanced features** > **Continue to activation**. Team name `Lakeview`, management account email = your plus address, verify, **Activate**. **This can't be undone.**
You now have three accounts: **Management**, **Identity Delegated Admin** (runs Identity Center), and your project account (workloads).

**3. Lock down the management account.** Sign in as **Root user** with the plus address. Account menu > **Security credentials** > **Assign MFA device** > Authenticator app. Then **Budgets**: confirm a **Zero spend budget** exists (activation usually creates one) or create one.
*Why:* root is the break glass login if the Okta connection ever fails.

**4. Open Identity Center.** AWS Settings > **Identity Delegated Admin** > AWS Console > **IAM Identity Center**. Switch the Region to the one the page names (usually **US East (N. Virginia)**). Don't click "Enable an instance"; one already exists.

**5. Turn on multi account permissions.** Settings > **Management** tab > **Enable**. The menu now shows **AWS accounts** and **Permission sets**.

## Part 2: SAML (10 min)

**6. Add the app.** Okta > Applications > Browse App Catalog > **AWS IAM Identity Center** > Add Integration.

**7. Start the switch.** AWS: Settings > **Identity source** > **Change identity source** > External identity provider. **Irreversible.**

**8. Swap metadata.** Copy AWS's **ACS URL** and **issuer URL** into the Okta app's Sign On tab (Advanced Sign-on Settings), username format **Email**, Save. In Okta: SAML Signing Certificates > Actions > **View IdP metadata** > save as XML > upload it to AWS > type ACCEPT > **Change identity source**.
📸 **#1** SAML authentication page showing the change succeeded.

## Part 3: SCIM (10 min)

**9. AWS side.** Settings > Identity source > Automatic provisioning > **Enable**. Copy the **SCIM endpoint** (IPv4 only) and the **access token** (shown once).

**10. Okta side.** App > Provisioning > Configure API Integration > paste both > **Test API Credentials** > Save. To App > Edit: **Create Users, Update User Attributes, Deactivate Users**.

**11. Push a group.** Directory > Groups > `AWS-S3-Analysts`, add Ava, assign the group to the app, then **Push Groups**.
📸 **#2** Push Groups = Active. 📸 **#3** Identity Center > Groups showing the group created by SCIM.

## Part 4: Least privilege (10 min)

**12. Write the permission set.** Permission sets > Create > Custom > inline policy from [`docs/s3-analyst-policy.json`](docs/s3-analyst-policy.json), name `S3-Analyst`, session **1 hour**.
📸 **#4** the permission set with its inline policy.

**13. Assign it to one account.** AWS accounts > your project account > Assign users or groups > `AWS-S3-Analysts` > `S3-Analyst`.
*Why only one:* each assignment creates a role in that account. Grant access only where the job happens.

## Part 5: Test and offboard (10 min)

**14. Sign in as Ava** (private window, your Okta URL without `-admin`) > AWS tile > project account > S3-Analyst. Set the Region to Ohio, open S3, try **Create bucket**.
📸 **#5** "Failed to create bucket ... s3:CreateBucket permission is required", with `S3-Analyst/ava...` in the top right.

**15. Offboard.** 📸 **#6a** Ava's access portal before. Remove Ava from the group in Okta. 📸 **#6b** Ava's Okta dashboard without the AWS tile. 📸 **#6c** Identity Center > Users: Ava **Disabled** (created by SCIM).

**16. Calendar reminder** to rotate the SCIM token before it expires in one year.

## Optional stretch: Terraform

[`terraform/main.tf`](terraform/main.tf) recreates the permission set and assignment as code. Run it with a profile in the delegated admin account, Region us-east-1, and pass `-var target_account_id=<project account id>`. Import the console made resources first (`terraform import`) or delete them, so Terraform owns them.

## Interview talking points

- **"How do users get into AWS?"** Okta SAML into IAM Identity Center; groups pushed by SCIM map to permission sets per account. No IAM users, no access keys.
- **"How do you offboard?"** One change in Okta. SCIM disables the user in AWS within seconds; 1 hour sessions cap anything already open.
- **"Why a delegated admin account?"** Identity work stays out of the management account, and the delegated admin can't grant access to the management account.
- **"Why is Identity Center in a different Region?"** It's an organization wide service with one home Region; workloads live in their own Regions.
