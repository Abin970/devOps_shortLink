# Shortlink runbook

Region `ap-south-1`. Cluster `shorlink-e6uc8u` (spelled like that). Service `shortlink-def-234ck0-service-f9jp7s83`. Task definition family `shortlink-def-234ck0`.

```bash
export AWS_DEFAULT_REGION=ap-south-1
CLUSTER=shorlink-e6uc8u
SERVICE=shortlink-def-234ck0-service-f9jp7s83
```

## Rollback

### How to tell what is live

```bash
curl -s https://short.abinjohn.com/healthz     # "version" is the commit SHA of the running build
aws ecs describe-services --cluster $CLUSTER --services $SERVICE \
  --query 'services[0].deployments[].{status:status,state:rolloutState,taskDef:taskDefinition,running:runningCount}'
```

Every merge to `master` registers a new task definition revision whose image is `shortlink:<commit SHA>`. The revision number tells you which build a deployment used. Images are never overwritten (immutable tags) and old ones stay in ECR, so any earlier revision can be started again.

### A bad deploy rolls itself back (checked in the drill on 2026-12-10)

The service has the deployment circuit breaker on, with rollback. If new tasks keep failing their health checks, ECS stops the rollout and goes back to the last good revision. Nothing needs doing to make this happen.

What the drill showed, for a build whose `/healthz` returned 503:

| Time | Event |
|---|---|
| 12:38 | Revision 6 registered, new tasks start next to the old ones |
| 12:41 to 12:50 | Targets fail with `Health checks failed with these codes: [503]`, tasks are replaced and fail again |
| 12:51 | `deployment failed: tasks failed to start`, `rolling back to deployment …` |
| 12:51 | Old revision (5) steady again, about 30 seconds after the rollback began |

- It took about 13 minutes from registering to rollback, because the breaker waits for at least 3 failed tasks and each one takes about 2 minutes to be judged unhealthy.
- The site kept answering with the old version the whole time. The old tasks are never stopped until the new ones are healthy.
- The GitHub `deploy` job fails when this happens. A red `deploy` job with green jobs before it means the image built and pushed, but production refused it.
- Revision 6 stays registered but unused. That is expected.

### A bad deploy that the health check does not catch

The breaker only reacts to tasks that fail to start or fail health checks. A build that starts fine and answers `/healthz` but is wrong in some other way (bad redirects, wrong data) is **not** rolled back automatically. Use the manual rollback below.

### Roll back by hand

Use this when the site is serving a bad version that the breaker did not catch, or when CI is broken and you cannot merge a revert.

1. Find the last good revision. Match the SHA to a commit you trust:
   ```bash
   aws ecs describe-task-definition --task-definition shortlink-def-234ck0:<N> \
     --query 'taskDefinition.containerDefinitions[0].image'
   ```
2. Point the service at it:
   ```bash
   aws ecs update-service --cluster $CLUSTER --service $SERVICE \
     --task-definition shortlink-def-234ck0:<N>
   aws ecs wait services-stable --cluster $CLUSTER --services $SERVICE
   ```
3. Confirm: `curl -s https://short.abinjohn.com/healthz` shows the SHA of that revision.

The console equivalent is ECS, the service, Update service, Revision, then pick the revision.

Status: run once on 2026-12-10, from revision 7 back to revision 5. The service replaced its tasks, reached a steady state at 14:43, and `/healthz` showed the revision 5 SHA. Note that this left `master` (revision 7's code) and production (revision 5's code) different until the next deploy.

### After any rollback

1. **Stop the next merge from redeploying the bad code.** A manual rollback does not change `master`. The next merge deploys whatever `master` contains. Either merge a revert of the bad commit first, or set the GitHub variable `DEPLOY_ENABLED` to `false` while you investigate.
2. **Revert through a pull request.** `git revert <bad commit>`, open a PR, merge it. The pipeline then deploys a good build as a new revision. In the drill this took about 3 minutes from merge to a steady service (revision 7).
3. **Check `/healthz`** shows the SHA of the revert merge, not the bad one.
4. **Set `DEPLOY_ENABLED` back to `true`** if you turned it off.

### Known gap

The deploy job starts from the newest task definition revision in the family, not the one the service is running. After a rollback the newest is still the bad revision. The deploy overwrites only the image and `APP_VERSION`, so a code-only bad change is harmless. If a bad change also altered other settings in the task definition (an environment variable, CPU, memory), those would carry into the next deploy. Check the newest revision's settings before merging the revert.

### Why the drill's bad build got through CI

The break was in the real Postgres check. The unit tests use a fake store and the smoke test only calls `/livez`, which ignores the database. Nothing in CI exercises the real database path, so only production health checks can catch that kind of bug.
