-- Run as a dedicated migration owner, not the Wapp pool role.
-- PostgreSQL 14+; separate projection catalog, not a Skills Factory migration.
begin;
create schema atlas_catalog;
revoke all on schema atlas_catalog from public;
create table atlas_catalog.workflowtb (
  uid bigint generated always as identity primary key,
  public_id uuid not null unique,
  workflow_key text not null unique check (length(workflow_key) between 1 and 500)
);
create table atlas_catalog.revisiontb (
  uid bigint generated always as identity primary key,
  public_id uuid not null unique,
  workflow_fk bigint not null references atlas_catalog.workflowtb(uid),
  revision_no bigint not null check (revision_no > 0),
  document_bytes bytea not null check (octet_length(document_bytes) between 1 and 2097152),
  document jsonb not null,
  source_bytes bytea check (octet_length(source_bytes) <= 2097152),
  document_sha256 text generated always as (encode(sha256(document_bytes),'hex')) stored,
  source_sha256 text generated always as (encode(sha256(source_bytes),'hex')) stored,
  inserted_at timestamptz not null default now(),
  unique (workflow_fk, revision_no),
  check (document = convert_from(document_bytes, 'UTF8')::jsonb),
  check (jsonb_typeof(document #> '{root,states}') is not distinct from 'array'),
  check (jsonb_array_length(document #> '{root,states}') <= 6000),
  check (source_bytes is null or convert_from(source_bytes,'UTF8') is not null)
);
-- Exposure is revocable without editing a revision. Absence means private.
create table atlas_catalog.shared_revisiontb (
  revision_fk bigint primary key references atlas_catalog.revisiontb(uid),
  shared_at timestamptz not null default now()
);
create function atlas_catalog.reject_revision_change() returns trigger
language plpgsql as $$ begin
  raise exception 'Atlas revision is immutable';
end; $$;
create trigger immutable_revision before update or delete on atlas_catalog.revisiontb
for each row execute function atlas_catalog.reject_revision_change();
create view atlas_catalog.shared_revisions with (security_barrier=true) as
select w.public_id as workflow_id, w.workflow_key,
       r.public_id as revision_id, r.revision_no,
       r.document, r.document_bytes, r.source_bytes,
       r.document_sha256, r.source_sha256, r.inserted_at
from atlas_catalog.workflowtb w
join atlas_catalog.revisiontb r on r.workflow_fk=w.uid
join atlas_catalog.shared_revisiontb s on s.revision_fk=r.uid;
revoke all on all tables in schema atlas_catalog from public;
revoke all on all functions in schema atlas_catalog from public;
-- Explicit privileges; the login configured in wappDef must not own this schema,
-- have direct table access, be a superuser, or inherit the ingestion role.
-- create role atlas_shared_reader nologin;
-- grant usage on schema atlas_catalog to atlas_shared_reader;
-- grant select on atlas_catalog.shared_revisions to atlas_shared_reader;
commit;
