create schema if not exists raw;

---Inspecting available schemas
select schema_name from information_schema.schemata s 
order by schema_name;