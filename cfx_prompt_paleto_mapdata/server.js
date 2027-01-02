const fs = require('fs');
const path = require('path');

const resourceName = GetCurrentResourceName();
const resourcePath = GetResourcePath(resourceName);
const resourceStreamPath = path.join(resourcePath, 'stream');

const walk = (dir) => fs.readdirSync(dir, { withFileTypes: true }).flatMap((file) => file.isDirectory() ? walk(path.join(dir, file.name)) : path.join(dir, file.name));

const resources = [];
const streamFiles = walk(resourceStreamPath);

for (const streamFile of streamFiles) {
	const relativePath = path.relative(resourcePath, streamFile);
	const baseName = path.basename(streamFile);
	const cacheString = RegisterResourceAsset(resourceName, relativePath);

	resources.push({
		fileName: baseName,
		cacheString,
	});
}

const resourcesDto = JSON.stringify(resources);

onNet('requestVertexHubResources/cfx_prompt_paleto_mapdata', () => {
	emitNet('registerVertexHubResources/cfx_prompt_paleto_mapdata', source, resourcesDto);
});
