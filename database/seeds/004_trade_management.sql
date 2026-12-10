BEGIN;
SET LOCAL search_path=public,pg_catalog;
INSERT INTO shipment_stages(stage_no,code,name) VALUES
(0,'funding_open','Funding open'),(1,'goods_purchased','Goods purchased'),(2,'loaded','Loaded at port'),(3,'at_sea','At sea'),(4,'customs_cleared','Customs cleared'),(5,'goods_sold','Goods sold'),(6,'profit_paid','Profit paid out')
ON CONFLICT(stage_no) DO NOTHING;
INSERT INTO step_templates(code,revision,name) VALUES('standard_export',1,'Standard export draft') ON CONFLICT(code,revision) DO NOTHING;
INSERT INTO step_template_items(template_id,sequence_no,name,planned_duration_days,stage_id,verification_required)
SELECT t.id,x.seq,x.name,0,s.id,x.verify FROM step_templates t CROSS JOIN
(VALUES(1,'Ordering',NULL::integer,false),(2,'Advances',NULL::integer,true),(3,'Purchase',1,true),(4,'Payments',NULL::integer,true),(5,'Loading',2,false),(6,'Transportation',3,false),(7,'Clearance',4,true),(8,'Receipts',NULL::integer,true),(9,'Invoicing',5,true)) x(seq,name,stage_no,verify)
LEFT JOIN shipment_stages s ON s.stage_no=x.stage_no
WHERE t.code='standard_export' AND t.revision=1 AND t.status='draft' AND NOT EXISTS(SELECT 1 FROM step_template_items i WHERE i.template_id=t.id AND i.sequence_no=x.seq)
ON CONFLICT(template_id,sequence_no) DO NOTHING;
COMMIT;
