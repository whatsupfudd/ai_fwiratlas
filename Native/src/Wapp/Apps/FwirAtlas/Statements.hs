{-# LANGUAGE QuasiQuotes #-}
module Wapp.Apps.FwirAtlas.Statements where

import Data.Int (Int32)
import Data.Text (Text)
import Data.UUID (UUID)
import Data.Vector (Vector)
import Hasql.Statement (Statement)
import qualified Hasql.TH as TH

-- The only relation visible to the restricted Native pool.
-- Textual JSON at the DB boundary avoids dependence on a jsonb codec version.
catalogStmt :: Statement (Text, Int32, Int32) (Vector Text)
catalogStmt = [TH.vectorStatement|
  select jsonb_build_object('workflow', x.workflow_id::text,
    'revision', x.revision_id::text, 'revisionNo', x.revision_no::text,
    'key', x.workflow_key, 'title', coalesce(x.document #>> '{identity,displayName}', x.workflow_key),
    'schema', x.document->>'schema', 'status', x.document->>'representationStatus')::text
  from (select distinct on (workflow_id) * from atlas_catalog.shared_revisions
        order by workflow_id, revision_no desc) x
  where strpos(lower(x.workflow_key || ' ' || coalesce(x.document #>> '{identity,displayName}', '')), lower($1::text)) > 0
  order by x.workflow_key, x.workflow_id
  limit $2::int4 offset $3::int4
|]

revisionsStmt :: Statement (UUID, Int32, Int32) (Vector Text)
revisionsStmt = [TH.vectorStatement|
  select jsonb_build_object('workflow', workflow_id::text,
    'revision', revision_id::text, 'revisionNo', revision_no::text,
    'schema', document->>'schema', 'status', document->>'representationStatus',
    'sha256', document_sha256, 'insertedAt', inserted_at)::text
  from atlas_catalog.shared_revisions
  where workflow_id=$1::uuid order by revision_no desc
  limit $2::int4 offset $3::int4
|]

-- (workflow, revision, raw UTF8 JSON, artifact digest)
revisionStmt :: Statement UUID (Maybe (UUID, UUID, Text, Text))
revisionStmt = [TH.maybeStatement|
  select workflow_id::uuid, revision_id::uuid,
    convert_from(document_bytes,'UTF8')::text, document_sha256::text
  from atlas_catalog.shared_revisions where revision_id=$1::uuid
|]

-- The comparison is one statement and only returns two accessible revisions
-- belonging to the same workflow, avoiding cross-workflow comparisons.
compareStmt :: Statement (UUID, UUID) (Maybe (Text, Text))
compareStmt = [TH.maybeStatement|
  select convert_from(a.document_bytes,'UTF8')::text,
         convert_from(b.document_bytes,'UTF8')::text
  from atlas_catalog.shared_revisions a
  join atlas_catalog.shared_revisions b on a.workflow_id=b.workflow_id
  where a.revision_id=$1::uuid and b.revision_id=$2::uuid
|]

sourceStmt :: Statement UUID (Maybe (Maybe Text, Maybe Text))
sourceStmt = [TH.maybeStatement|
  select convert_from(source_bytes,'UTF8')::text?, source_sha256::text?
  from atlas_catalog.shared_revisions where revision_id=$1::uuid
|]
