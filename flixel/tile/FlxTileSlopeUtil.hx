package flixel.tile;

import flixel.FlxCamera;
import flixel.FlxG;
import flixel.math.FlxMatrix;
import flixel.math.FlxPoint;
import flixel.physics.FlxCollider;
import flixel.tile.FlxTilemap;
import flixel.util.FlxColor;
import flixel.util.FlxDestroyUtil;
import flixel.util.FlxDirectionFlags;
import openfl.display.BitmapData;
import openfl.display.BlendMode;
import openfl.geom.ColorTransform;
import openfl.geom.Point;
import openfl.geom.Rectangle;

using flixel.physics.FlxCollider.FlxColliderUtil;

/**
 * Used to define the "normal" or orthogonal edges of a slope, 
 */
@:forward(up, down, left, right, has, hasAny, and, toString)
enum abstract FlxSlopeEdges(FlxDirectionFlags)
{
	/** ◥ **/
	var NE = cast 0x0110; // UP   | RIGHT
	
	/** ◤ **/
	var NW = cast 0x0101; // UP   | LEFT 
	
	/** ◢ **/
	var SE = cast 0x1010; // DOWN | RIGHT
	
	/** ◣ **/
	var SW = cast 0x1001; // DOWN | LEFT
	
	var self(get, never):FlxSlopeEdges;
	
	inline function get_self():FlxSlopeEdges
	{
		#if (haxe >= version("4.3.0"))
		return abstract;
		#else
		return cast this;
		#end
	}
	
	inline public function isSlopingUp()
	{
		return this.up == this.left;
	}
	
	inline public function getSlopeSign()
	{
		return isSlopingUp() ? -1 : 1;
	}
	
	/**
	 * The position of the slopes y intercept relative to the left of the tile, from `0` to `1`
	 * where `1` is the bottom of the tile and `0` is the top
	 */
	public function getYIntercept(grade:FlxSlopeGrade):Float
	{
		return switch [grade, self]
		{
			case [NONE, _]:
				0;
			case [NORMAL, _]:
				isSlopingUp() ? 1.0 : 0.0;
			case [STEEP (THICK), SE] | [STEEP (THIN ), NW]:  1.0; // slope up
			case [STEEP (THIN ), SE] | [STEEP (THICK), NW]:  2.0; // slope up
			case [GENTLE(THICK), SW] | [GENTLE(THIN ), NE]:  0.0; // slope down
			case [GENTLE(THIN ), SW] | [GENTLE(THICK), NE]:  0.5; // slope down
			case [STEEP (THIN ), SW] | [STEEP (THICK), NE]:  0.0; // slope down
			case [STEEP (THICK), SW] | [STEEP (THIN ), NE]: -1.0; // slope down
			case [GENTLE(THIN ), SE] | [GENTLE(THICK), NW]:  1.0; // slope up
			case [GENTLE(THICK), SE] | [GENTLE(THIN ), NW]:  0.5; // slope up
		}
	}
	
	public function getSlope(grade:FlxSlopeGrade):Float
	{
		return getSlopeSign() * grade.getAbsSlope();
	}
	
	public function anyAreSolid(dir:FlxDirectionFlags)
	{
		// return this.not().hasAny(dir);
		return this.hasAny(dir);
	}
}

enum FlxSlopeSeparationMode
{
	/**
	 * Slope overlaps are resolved entirely on the Y axis.
	 * Use this to maintain a constant X velocity throughout slopes
	 */
	VERTICAL;
	
	/**
	 * Slope overlaps are separated in the direction of the slopes normal.
	 * Use this to have objects slow down while going uphill and
	 * speed up (when gluedown is used) downhill
	 */
	NORMAL;
}

@:using(flixel.tile.FlxTileSlopeUtil)
enum FlxSlopeGrade
{
	STEEP(type:SlopeGradeType);
	GENTLE(type:SlopeGradeType);
	NORMAL;
	NONE;
}

enum SlopeGradeType
{
	THICK;
	THIN;
}

@:access(flixel.FlxObject)
class FlxTileSlopeUtil
{
	/**
	 * Used to compute collsiion forces on a sloped tile
	 * 
	 * @param edges   Which edges of the tile are normal
	 * @param grade   The slope of the tile
	 * @param mode    How to resolve slope overlaps
	 * @param result  Optional result vector, if `null` a new one is created
	 */
	static public function computeOverlap
	(
		tile:FlxCollider,
		object:FlxCollider,
		edges:FlxSlopeEdges,
		grade:FlxSlopeGrade,
		mode:FlxSlopeSeparationMode,
		?result:FlxPoint
	)
	{
		if (grade == NONE)
			return FlxColliderUtil.computeBoundsOverlap(tile, object, result);
		
		if (result == null)
			result = FlxPoint.get();
		
		final allowCollisions = tile.allowCollisions.and(object.allowCollisions.flip());
		
		if (allowCollisions == NONE)
			return result.set(0, 0);
		
		final moveDir = FlxColliderUtil.getCollisionEdges(tile, object);
		// Do nothing IF the objects are NOT moving
		if (moveDir == NONE)
		{
			// Special case for when they are not moving, we still wanna separate
			if (FlxColliderUtil.lastOverlapped(tile, object))
			{
				switch mode
				{
					case VERTICAL:
						return computeStillOverlapOnlyVertHelper(tile, object, allowCollisions, edges, grade, result);
					case NORMAL:
						throw "NORMAL mode not yet implemented";
				}
			}
			
			return result.set(0, 0);
		}
		
		switch mode
		{
			case VERTICAL:
				return computeOverlapOnlyVert(tile, object, edges, grade, allowCollisions, moveDir, result);
			case NORMAL:
				throw "NORMAL mode not yet implemented";
		}
	}
	
	static function computeOverlapOnlyVert
	(
		tile:FlxCollider,
		object:FlxCollider,
		edges:FlxSlopeEdges,
		grade:FlxSlopeGrade,
		allowCollisions:FlxDirectionFlags,
		moveDir:FlxDirectionFlags,
		result:FlxPoint
	)
	{
		final dir = allowCollisions.and(moveDir);
		if (dir == NONE)
			return result.set(0, 0);
		
		// only X
		if (dir.hasAny(LEFT | RIGHT) && !dir.hasAny(UP | DOWN))
		{
			final overlapX = computeOverlapVertOnlyX(tile, object, edges, grade);
			return result.set(Math.isFinite(overlapX) ? overlapX : 0, 0);
		}
		
		// only Y
		if (!dir.hasAny(LEFT | RIGHT) && dir.hasAny(UP | DOWN))
		{
			final overlapY = computeOverlapVertOnlyY(tile, object, edges, grade);
			
			return result.set(0, overlapY);
		}
		
		result.set(computeOverlapVertOnlyX(tile, object, edges, grade), computeOverlapVertOnlyY(tile, object, edges, grade));
		
		if (Math.isFinite(result.x) == false)
		{
			result.x = 0;
			return result;
		}
		
		final diff = FlxPoint.get();
		// Separate to the axis that has the least "deviation" from the original path
		final lengthX = diff.set(tile.deltaX - result.x, tile.deltaY).length + abs(result.x);
		final lengthY = diff.set(tile.deltaX, tile.deltaY - result.y).length + abs(result.y);
		diff.put();

		if (lengthX >= lengthY)
			result.x = 0;
		else
			result.y = 0;
		
		return result;
	}
	
	/**
	 * Computes the overlap to the nearest collidable edge. This assumes both colliders aren't
	 * moving, unlike `computeBoundsOverlap` which biases toward the direction of movement
	 * 
	 * @param   result  Optional point to use for the result
	 */
	static public function computeStillOverlapOnlyVert(a:FlxCollider, b:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade, ?result:FlxPoint)
	{
		if (result == null)
			result = FlxPoint.get();
		
		final allowed = a.allowCollisions.and(b.allowCollisions.flip());
		if (allowed.hasAny(ANY))
			return computeStillOverlapOnlyVertHelper(a, b, allowed, edges, grade, result);
		return result.set(0, 0);
	}
	
	static function computeStillOverlapOnlyVertHelper(a:FlxCollider, b:FlxCollider, allowed:FlxDirectionFlags, edges:FlxSlopeEdges, grade:FlxSlopeGrade, result:FlxPoint)
	{
		result.set(0, 0);
		
		if (allowed.has(LEFT | RIGHT))
		{
			final l = FlxColliderUtil.computeBoundsOverlapLeft(a, b);
			final r = FlxColliderUtil.computeBoundsOverlapRight(a, b);
			result.x = (abs(l) < abs(r) ? l : r);
		}
		else if (allowed.left)
			result.x = FlxColliderUtil.computeBoundsOverlapLeft(a, b);
		else if (allowed.right)
			result.x = FlxColliderUtil.computeBoundsOverlapRight(a, b);
		
		if (allowed.has(UP | DOWN))
		{
			final u = computeOverlapVertOnlyUp(a, b, edges, grade);
			final d = computeOverlapVertOnlyDown(a, b, edges, grade);
			result.y = (abs(u) < abs(d) ? u : d);
		}
		else if (allowed.up)
			result.y = computeOverlapVertOnlyUp(a, b, edges, grade);
		else if (allowed.down)
			result.y = computeOverlapVertOnlyDown(a, b, edges, grade);
		
		if (allowed.hasAny(LEFT | RIGHT) && allowed.hasAny(UP | DOWN))
		{
			if (abs(result.x) > abs(result.y))
				result.x = 0;
			else
				result.y = 0;
		}
		
		return result;
	}
	
	static function checkHitSolidWallX(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges)
	{
		final solidCollisions = edges.and(FlxColliderUtil.getCollisionEdgesX(tile, object));
		return (solidCollisions.right && object.last.x >= tile.x + tile.width)
			|| (solidCollisions.left && object.last.x + object.width <= tile.x);
	}
	
	static function checkHitSolidWallY(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges)
	{
		final solidCollisions = edges.and(FlxColliderUtil.getCollisionEdgesY(tile, object));
		return (solidCollisions.down && object.last.y >= tile.y + tile.height)
			|| (solidCollisions.up && object.last.y + object.height <= tile.y);
	}
	
	static public function computeOverlapVertOnlyX(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade)
	{
		final overlapY = computeSlopeOverlapY(tile, object, edges, grade);
		// check if they're hitting the solid edges
		if (overlapY != 0 && tile.overlapsBounds(object))
		{
			final overlapX = FlxColliderUtil.computeBoundsOverlapX(tile, object);
			
			// Small bias towards resolving vertically, otherwise they will clip into slopes
			final absSlope = grade.getAbsSlope();
			final bias = 2 * (absSlope + 1);
			
			if (checkHitSolidWallX(tile, object, edges) || abs(overlapY / absSlope) - bias > abs(overlapX))
				return overlapX;
		}
		
		// let y separate
		return Math.POSITIVE_INFINITY;
	}
	
	static public function computeOverlapVertOnlyY(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade)
	{
		if (checkHitSolidWallY(tile, object, edges) && tile.overlapsBounds(object))
			return FlxColliderUtil.computeBoundsOverlapY(tile, object);
		
		return computeSlopeOverlapY(tile, object, edges, grade);
	}
	
	static public function computeOverlapVertOnlyUp(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade):Float
	{
		if (edges.up)
			return FlxColliderUtil.computeBoundsOverlapUp(tile, object);
		
		// classic slope forumla y = mx + b
		final slope = edges.getSlope(grade);
		final worldX = slope > 0 ? max(tile.x, object.x) : min(tile.x + tile.width, object.x + object.width);
		final slopeY = getSlopeYAtHelper(tile, worldX, slope, edges.getYIntercept(grade));
		
		if (object.y + object.height > slopeY)
			return slopeY - (object.y + object.height);
		
		return 0;
	}
	
	static public function computeOverlapVertOnlyDown(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade):Float
	{
		if (edges.down)
			return FlxColliderUtil.computeBoundsOverlapDown(tile, object);
		
		// classic slope forumla y = mx + b
		final slope = edges.getSlope(grade);
		final worldX = slope < 0 ? max(tile.x, object.x) : min(tile.x + tile.width, object.x + object.width);
		final slopeY = getSlopeYAtHelper(tile, worldX, slope, edges.getYIntercept(grade));
		
		if (object.y < slopeY)
			return slopeY - object.y;
		
		return 0;
	}
	
	static function computeSlopeOverlapY(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade):Float
	{
		if (!tile.overlapsBounds(object))
			return 0;
		
		// Check if y intercept is outside of this tile
		final solidBottom = edges.down;
		final slope = edges.getSlope(grade);
		final useLeftCorner = slope > 0 == solidBottom;
		final objX = useLeftCorner ? max(tile.x, object.x) : min(tile.x + tile.width, object.x + object.width);
		
		// classic slope forumla y = mx + b
		final slopeY = getSlopeYAtHelper(tile, objX, slope, edges.getYIntercept(grade));
		
		// TODO: (I forgot what this is for)
		// final isOutsideTileY = (slopeY < tile.y || slopeY >= tile.y + tile.height);
		// final isOutsideTile = isOutsideTileY
		// 	&& (useLeftCorner ? object.x + object.width < tile.x : object.x >= tile.x + tile.width);
		// if (isOutsideTile)
		// 	return 0;
		
		// check bottom
		if (solidBottom && object.y + object.height > slopeY)
			return slopeY - (object.y + object.height);
		
		if (!solidBottom && object.y < slopeY)
			return slopeY - object.y;
		
		return 0;
	}
	
	
	inline static var GLUE_SNAP = 2;
	// public static function applyGlueDown(tile:FlxTile, object:FlxObject, glueDownVelocity:Float, edges:FlxSlopeEdges, grade:FlxSlopeGrade)
	public static function applyGlueDown(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade, glueDownVelocity:Float, snapping = 1.0)
	{
		if (glueDownVelocity <= 0)
			return;
		
		// final slope = edges.getSlope(grade);
		// final b = tile.y + edges.getYIntercept(grade);
		// final isInTile = (object.x < tile.x + tile.width && object.x + object.width > tile.x); 
		// if (glueDownVelocity > 0 && isInTile && FlxColliderUtil.getCollisionEdgesY(tile, object).up)
		// if (glueDownVelocity > 0 && isInTile && overlap.y < 0)
		// if (isOnSlope(tile, object))
		if (FlxColliderUtil.getCollisionEdgesY(tile, object).has(UP))
		{
			final slope = edges.getSlope(grade);
			final yInt = edges.getYIntercept(grade);
			// final useLeftCorner = slope > 0;
			// final objectLastX = useLeftCorner ? object.last.x : object.last.x + object.width;
			final objectLastX = slope > 0 ? object.last.x : object.last.x + object.width;
			// final lastY = slope * (objectLastX - tile.x) + b;
			// function round(n:Float) { return Math.round(n * 100) / 100; }
			// FlxG.watch.addQuick("down", '${round(object.last.y + object.height + 1)} > ${round(lastY)}');
			if (object.last.y < getSlopeYAtHelper(tile, objectLastX, slope, yInt))
			{
				object.velocity.y = glueDownVelocity;
				if (isInSlopeHelper(tile, object, edges.down, slope, yInt, snapping))
					object.touching = object.touching.with(FLOOR);
			}
			// FlxG.watch.addQuick("v", round(object.velocity.y));
		}
	}
	
	static function getSlopeYAt(tile:FlxCollider, worldX:Float, edges:FlxSlopeEdges, grade:FlxSlopeGrade)
	{
		return getSlopeYAtHelper(tile, worldX, edges.getSlope(grade), edges.getYIntercept(grade));
	}
	
	static inline function getSlopeYAtHelper(tile:FlxCollider, worldX:Float, slope:Float, yInt:Float)
	{
		return slope * (worldX - tile.x) + tile.y + (yInt * tile.height);
	}
	
	static function isInSlope(tile:FlxCollider, object:FlxCollider, edges:FlxSlopeEdges, grade:FlxSlopeGrade, margin:Float = 0)
	{
		return isInSlopeHelper(tile, object, edges.down, edges.getSlope(grade), edges.getYIntercept(grade), margin);
	}
	
	static inline function isInSlopeHelper(tile:FlxCollider, object:FlxCollider, solidBottom:Bool, slope:Float, yInt:Float, margin:Float = 0)
	{
		final useLeftCorner = slope > 0;
		final objX = useLeftCorner ? object.x : object.x + object.width;
		final slopeY = getSlopeYAtHelper(tile, objX, slope, yInt);
		
		// check bottom
		return solidBottom
			? (object.y + object.height + margin > slopeY)
			: (object.y - margin < slopeY);
	}
	
	static public function getAbsSlope(grade:FlxSlopeGrade)
	{
		return switch grade
		{
			case STEEP(_): 2.0;
			case GENTLE(_): 0.5;
			case NORMAL: 1.0;
			case NONE: 0.0;
		}
	}
}

private inline function abs(n:Float)
{
	return n > 0 ? n : -n;
}

private inline function min(a:Float, b:Float)
{
	return a < b ? a : b;
}

private inline function max(a:Float, b:Float)
{
	return a > b ? a : b;
}