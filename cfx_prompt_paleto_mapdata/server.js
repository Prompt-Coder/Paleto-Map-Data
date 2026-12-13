// FiveM for GTAV Enhanced can't re-register this MapData's files at runtime (the Legacy one does), so its copies
// of vanilla files win over other resources' copies only by starting after them.
console.log(`[${GetCurrentResourceName()}] Enhanced: start this resource after every other map, with its own ensure line at the end of server.cfg, outside any [folder] started earlier, or another map's copy of a vanilla file can win over this MapData.`);
