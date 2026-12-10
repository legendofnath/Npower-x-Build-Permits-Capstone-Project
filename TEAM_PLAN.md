# Team Plan: Group 6

AWS Solutions Architect capstone: building permits data lake and analytics dashboard (see README.md).

## Roles

| Role | Owner | Responsibilities |
|---|---|---|
| Project lead, documentation, demo | Nathan | Task board, weekly check-in, decisions log, documentation, final demo |
| Infrastructure and architecture | Eric, Manjilia | Architecture approval, S3 and core service setup, cost checks |
| Integration and automation | Sarah | Data source inventory, Glue crawler and job, ingestion flow |
| Security and IAM | Liaquathkhan | Role and policy review, least privilege, CloudTrail and encryption checks |

## Discord channels

- `#announcements`: team-wide updates from the project lead
- `#decisions`: every agreed decision, with a link to the entry in DECISIONS.md
- `#aws-setup`: sign-in help, IAM and naming questions
- `#questions`: everything else
- `#demo-prep`: demo planning and rehearsal notes

## Week 1 checklist

- [ ] Kickoff posted in `#announcements` (Nathan)
- [ ] Each person replies in `#announcements` with their role and questions (everyone)
- [ ] Discord channels created (Nathan)
- [ ] Task board created with task, owner, status, due date (Nathan)
- [ ] Weekly 30-minute check-in scheduled (Nathan)
- [ ] Everyone signs in to the Group_6 AWS console and sets a new password (everyone)
- [ ] Architecture draft from README posted to `#decisions` for approval (Eric, Manjilia)
- [ ] Data source list and arrival method posted (Sarah)
- [ ] IAM and policy review checklist posted to `#aws-setup` (Liaquathkhan)
- [ ] Running resources checked at end of week (everyone)

## Weekly check-in questions

1. What did you finish?
2. What is blocked?
3. What do you need from someone else?

## AWS conventions (Group 6)

- Region: us-east-1 (N. Virginia)
- Names use `g6`, for example `capstone-g6-ec2-webserver`, `g6-web-01`, `capstone-g6-permits-<random digits>`
- Every resource gets tags `Project = Capstone` and `Owner = Group_6`
- Roles and users start with `capstone-` and use the `CapstoneBoundary` permissions boundary
- Create roles in IAM first, not from inside service wizards
- Stop or delete unused resources when finished; running resources cost money
