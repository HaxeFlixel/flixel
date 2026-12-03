package flixel.tile;

import flixel.FlxBasic;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.math.FlxPoint;
import flixel.math.FlxRect;
import flixel.physics.FlxCollider;
import flixel.tile.FlxTile;
import flixel.tile.FlxTileSlopeUtil;
import flixel.tile.FlxTilemap;
import flixel.util.FlxAxes;
import flixel.util.FlxColor;
import flixel.util.FlxDirectionFlags;
import openfl.display.Graphics;

using flixel.util.FlxCollision;

@:nullSafety(Strict)
class FlxSlopeTilemap extends FlxTypedTilemap<FlxSlopeTile>
{
	/**
	 * Determines the "sticking" force applied to objects that are traveling down slopes.
	 * `0` means no force, higher values make it stick on steeper slopes
	 */
	public var glueDownVelocity:Float = 0;
	
	/**
	 * Determines how to separate objects on slopes. Use `VERTICAL` to maintain an object's
	 * X velocity while navigating slopes, use `NORMAL` for more "realistic" behavior
	 */
	public var separationMode:FlxSlopeSeparationMode = VERTICAL;
	
	override function createTile(index:Int, width:Float, height:Float):FlxSlopeTile
	{
		final visible = index >= _drawIndex;
		final allowCollisions = index >= _collideIndex ? this.allowCollisions : FlxDirectionFlags.NONE;
		return new FlxSlopeTile(cast this, index, width, height, visible, allowCollisions);
	}
	
	public function setTileSlope(tileIndex:Int, edges:FlxSlopeEdges, grade:FlxSlopeGrade)
	{
		if (tileIndex < 0)
		{
			FlxG.log.error('Invalid tileIndex: $tileIndex');
			return;
		}
		
		if (tileIndex >= _tileObjects.length)
		{
			FlxG.log.error('Invalid tileIndex: $tileIndex, num tiles: ${_tileObjects.length}');
			return;
		}
		
		final tile = _tileObjects[tileIndex];
		tile.setSlope(edges, grade);
		
		if (edges.down)
		{
			function applyGlue (object:IFlxCollider)
			{
				final obj = object.getCollider();
				if (obj.wasTouching.down || obj.touching.down)
					FlxTileSlopeUtil.applyGlueDown(tile.getCollider(), obj, tile.edges, tile.grade, glueDownVelocity);
			}
			
			tile.collider.onPreSeparate.add((obj, _, _)->applyGlue(obj));
			tile.collider.onSeparate.add((obj, overlapX, overlapY)->if (overlapY > 0) applyGlue(obj));
		}
	}
}

class FlxSlopeTile extends FlxTile
{
	public var edges:FlxSlopeEdges = NW;
	public var grade:FlxSlopeGrade = NONE;
	
	var separationModeOverride:Null<FlxSlopeSeparationMode> = null;
	
	/**
	 * Shortcut for `tilemap.separationMode` Determines how to separate objects on slopes. Use
	 * `VERTICAL` to maintain an object's X velocity while navigating slopes, use `NORMAL` for more
	 * "realistic" behavior
	 */
	public var separationMode(get, never):FlxSlopeSeparationMode;
	inline function get_separationMode()
	{
		return separationModeOverride == null ? slopeTilemap.separationMode : separationModeOverride;
	}
	
	var slopeTilemap(get, never):FlxSlopeTilemap;
	inline function get_slopeTilemap() return cast tilemap;
	
	public function new (tilemap:FlxSlopeTilemap, index, width, height, visible, allowCollisions)
	{
		super((cast tilemap:FlxTypedTilemap<FlxTile>), index, width, height, visible, allowCollisions);
	}
	
	public function setSlope(edges:FlxSlopeEdges, grade:FlxSlopeGrade)
	{
		this.edges = edges;
		this.grade = grade;
		#if FLX_DEBUG
		customDebugDraw = !grade.match(NONE);
		#end
		collider.type = SHAPE(CUSTOM('slope-tile-$grade-$edges', computeCollisionOverlapHelper));
	}
	
	function computeCollisionOverlapHelper(b, ?result)
	{
		return defaultComputeCollisionOverlap(this, b, result);
	}
	
	static function defaultComputeCollisionOverlap(tile:FlxSlopeTile, b:IFlxCollider, ?result)
	{
		FlxG.watch.addQuick('in.${tile.grade}', tile.mapIndex);
		return FlxTileSlopeUtil.computeOverlap
		(
			tile.getCollider(), b.getCollider(), tile.edges, tile.grade, tile.separationMode, result
		);
	}
	
	#if html5
	override function drawDebugBoundingBoxColor(gfx:Graphics, rect:FlxRect, color:FlxColor)
	{
		gfx.lineStyle(1, color, 0.75);
		inline function drawTriangle(x1, y1, x2, y2, x3, y3)
		{
			gfx.moveTo(x1, y1);
			gfx.lineTo(x2, y2);
			gfx.lineTo(x3, y3);
			gfx.lineTo(x1, y1);
		}
		
		inline function drawQuad(x1, y1, x2, y2, x3, y3, x4, y4)
		{
			gfx.moveTo(x1, y1);
			gfx.lineTo(x2, y2);
			gfx.lineTo(x3, y3);
			gfx.lineTo(x4, y4);
			gfx.lineTo(x1, y1);
		}
		
		final x1 = rect.left + 0.5;
		final y1 = rect.top + 0.5;
		final x2 = rect.right - 1.0;
		final y2 = rect.bottom - 1.0;
		final xC = rect.x + rect.width / 2;
		final yC = rect.y + rect.height / 2;
		
		switch [edges, grade]
		{
			case [_, NONE]:
			case [NE, NORMAL]: drawTriangle(x1, y1, x2, y1, x2, y2);
			case [NW, NORMAL]: drawTriangle(x1, y1, x2, y1, x1, y2);
			case [SE, NORMAL]: drawTriangle(x2, y1, x2, y2, x1, y2);
			case [SW, NORMAL]: drawTriangle(x1, y1, x2, y2, x1, y2);
			case [NE, GENTLE(THIN)]: drawTriangle(x1, y1, x2, y1, x2, yC);
			case [NW, GENTLE(THIN)]: drawTriangle(x1, y1, x2, y1, x1, yC);
			case [SE, GENTLE(THIN)]: drawTriangle(x1, y2, x2, yC, x2, y2);
			case [SW, GENTLE(THIN)]: drawTriangle(x1, yC, x2, y2, x1, y2);
			case [NE, GENTLE(THICK)]: drawQuad(x1, y1, x2, y1, x2, y2, x1, yC);
			case [NW, GENTLE(THICK)]: drawQuad(x1, y1, x2, y1, x2, yC, x1, y2);
			case [SE, GENTLE(THICK)]: drawQuad(x1, yC, x2, y1, x2, y2, x1, y2);
			case [SW, GENTLE(THICK)]: drawQuad(x1, y1, x2, yC, x2, y2, x1, y2);
			
			case [NE, STEEP(THIN)]: drawTriangle(xC, y1, x2, y1, x2, y2);
			case [NW, STEEP(THIN)]: drawTriangle(x1, y1, xC, y1, x1, y2);
			case [SE, STEEP(THIN)]: drawTriangle(x2, y1, x2, y2, xC, y2);
			case [SW, STEEP(THIN)]: drawTriangle(x1, y1, xC, y2, x1, y2);
			case [NE, STEEP(THICK)]: drawQuad(x1, y1, x2, y1, x2, y2, xC, y2);
			case [NW, STEEP(THICK)]: drawQuad(x1, y1, x2, y1, xC, y2, x1, y2);
			case [SE, STEEP(THICK)]: drawQuad(xC, y1, x2, y1, x2, y2, x1, y2);
			case [SW, STEEP(THICK)]: drawQuad(x1, y1, xC, y1, x2, y2, x1, y2);
			//
			// case [NE, _]: drawTriangle(x1, y1, x2, y1, x2, y2);
			// case [NW, _]: drawTriangle(x1, y1, x2, y1, x1, y2);
			// case [SE, _]: drawTriangle(x2, y1, x2, y2, x1, y2);
			// case [SW, _]: drawTriangle(x1, y1, x2, y2, x1, y2);
		}
	}
	#end
}