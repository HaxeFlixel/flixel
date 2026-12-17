package flixel.math;

import haxe.PosInfos;
import massive.munit.Assert;

class FlxPointTest extends FlxTest
{
	var point1:FlxPoint;
	var point2:FlxPoint;

	@Before
	function before():Void
	{
		point1 = new FlxPoint();
		point2 = new FlxPoint();
	}

	@Test
	function testZeroVectorSetLength():Void
	{
		point1.length = 10;

		Assert.isTrue(point1.equals(new FlxPoint(0, 0)));
	}

	@Test
	function testSetLengthToZero():Void
	{
		point1.set(1, 1);
		point1.length = 0;

		Assert.isTrue(point1.equals(new FlxPoint(0, 0)));
	}

	@Test
	function testUnitVectorSetLength():Void
	{
		point1.set(1, 1);
		point1.length = Math.sqrt(2) * 2;

		var xIsInRange = (point1.x > 1.999 && point1.x < 2.001);
		var yIsInRange = (point1.y > 1.999 && point1.y < 2.001);
		Assert.isTrue(xIsInRange);
		Assert.isTrue(yIsInRange);
	}

	@Test
	function testDistanceTo():Void
	{
		assertDistanceTo(0, 0, 0, 0, 0);
		assertDistanceTo(0, 0, 1, 0, 1);
		assertDistanceTo(0, 0, 0, 1, 1);
		assertDistanceTo(0, 0, -1, 0, 1);
		assertDistanceTo(0, 0, 0, -1, 1);

		assertDistanceTo(0, 0, 1, 1, Math.sqrt(2));
		assertDistanceTo(0, 0, -1, 1, Math.sqrt(2));
		assertDistanceTo(0, 0, 1, -1, Math.sqrt(2));
		assertDistanceTo(0, 0, -1, -1, Math.sqrt(2));

		assertDistanceTo(3, 4, 0, 0, 5);
		assertDistanceTo(-3, -4, 0, 0, 5);
		assertDistanceTo(3, 4, -3, -4, 10);

		assertDistanceTo(5, 5, 10, 10, Math.sqrt(50));
		assertDistanceTo(-5, -5, -10, -10, Math.sqrt(50));

		assertDistanceTo(7, -3, -2, 6, Math.sqrt(162));
		assertDistanceTo(-7, 3, 2, -6, Math.sqrt(162));
	}

	function assertDistanceTo(x0, y0, x1, y1, expected:Float):Void
	{
		point1.set(x0, y0);
		point2.set(x1, y1);
		FlxAssert.areNear(point1.distanceTo(point2), expected);
		FlxAssert.areNear(point2.distanceTo(point1), expected);
		FlxAssert.areNear(point1.dist(point2), expected);
		FlxAssert.areNear(point2.dist(point1), expected);
		FlxAssert.areNear(point1.distanceSquaredTo(point2), expected * expected);
		FlxAssert.areNear(point2.distanceSquaredTo(point1), expected * expected);
		FlxAssert.areNear(point1.distSquared(point2), expected * expected);
		FlxAssert.areNear(point2.distSquared(point1), expected * expected);
	}

	@Test
	function testDegreesBetween():Void
	{
		point1.set(0, 1);
		point2.set(1, 0);

		Assert.areEqual(90, point1.degreesBetween(point2));
	}

	@Test
	function testAddNew():Void
	{
		point1.set(1, 2);
		point2.set(3, 5);

		Assert.isTrue(point1.addNew(point2).equals(new FlxPoint(4, 7)));
		Assert.isTrue(point1.equals(new FlxPoint(1, 2)));
	}

	@Test
	function testSubtractNew():Void
	{
		point1.set(1, 2);
		point2.set(3, 5);

		Assert.isTrue(point1.subtractNew(point2).equals(new FlxPoint(-2, -3)));
		Assert.isTrue(point1.equals(new FlxPoint(1, 2)));
	}

	@Test // #1959
	function testNormalizeZero():Void
	{
		point1.set(0, 0);
		var normalized = point1.normalize();
		Assert.isTrue(normalized.equals(new FlxPoint(0, 0)));
	}

	@Test
	function testEqualsTrue()
	{
		point1.set(10, 10);
		point2.set(10, 10);

		Assert.isTrue(point1.equals(point2));

		FlxAssert.pointsEqual(point1, point2);
	}

	@Test
	function testEqualsFalse()
	{
		point1.set(10, 10.1);
		point2.set(10, 10);

		Assert.isFalse(point1.equals(point2));

		FlxAssert.pointsNotEqual(point1, point2);
	}

	@Test
	function testAngleTo()
	{
		//              x1,  y1,  x2,  y2, expected angle
		assertdegreesTo(   0,   0,   0,   0,   0);
		assertdegreesTo(   0,   0, 100,   0,   0);
		assertdegreesTo(   0,   0, 100, 100,  45);
		assertdegreesTo(   0,   0,   0, 100,  90);
		assertdegreesTo(   0,   0,-100, 100, 135);
		assertdegreesTo( 100,   0,   0,   0, 180);
		assertdegreesTo( 600,-200, 500,-300,-135);
		assertdegreesTo( 600,-200, 600,-300, -90);
		assertdegreesTo( 600,-200, 700,-300, -45);

		var sqrt3 = Math.sqrt(3);
		assertdegreesTo(0, 0, sqrt3, 1, 30);
		assertdegreesTo(0, 0, 1, sqrt3, 60);
	}

	function assertdegreesTo(x1, y1, x2, y2, expected:Float, precision = 0.0001, ?msg:String, ?info:PosInfos)
	{
		var actual = point1.set(x1, y1).degreesTo(point2.set(x2, y2));
		Assert.areEqual(expected, Math.round(actual / precision) * precision, msg, info);
	}

	@Test
	@:haxe.warning("-WDeprecated")
	function testOperators()
	{
		point1.set(1, 2);
		point2.set(4, 8);

		assertPointEquals(point1 + point2, 5, 10);
		assertPointEquals(point1 - point2, -3, -6);
		assertPointEquals(point2 - point1, 3, 6);
		assertPointEquals(point1 * 2.0, 2, 4);
		assertPointEquals(point1 * 2, 2, 4);
		point1 += point2;
		assertPointEquals(point1, 5, 10);
		point1 -= point2;
		assertPointEquals(point1, 1, 2);
		point1 *= 10;
		assertPointEquals(point1, 10, 20);
		point1 /= 10;
		assertPointEquals(point1, 1, 2);

		var pointF = point2.copyToFlash();

		assertPointEquals(point1 + pointF, 5, 10);
		assertPointEquals(point1 - pointF, -3, -6);
		assertPointEquals(pointF - point1, 3, 6);
		point1 += pointF;
		assertPointEquals(point1, 5, 10);
		point1 -= pointF;
		assertPointEquals(point1, 1, 2);
	}

	@Test
	function testPivotDegrees()
	{
		// Pivot around point in same quadrant
		point1.set(10, 10);
		point2.set(5, 5);
		assertPointNearlyEquals(point1.pivotDegrees(point2, 180), 0, 0);
		
		// pivot around origin
		point1.set(1, 10);
		point2.set();
		assertPointNearlyEquals(point1.pivotDegrees(point2, 90), -10, 1);
		
		// pivot around point in different quadrant
		point1.set(10, 10);
		point2.set(-1, -1);
		assertPointNearlyEquals(point1.pivotDegrees(point2, 45), -1, 14.55);
	}
	
	@Test
	function testSetXY()
	{
		point1.set(1, 2);
		point1.setXY(10);
		FlxAssert.pointNearXY(10, 10, point1);
	}
	
	@Test
	function testDot()
	{
		point1.set(0, 1);
		point2.set(2, 5);
		Assert.areEqual(point1.dot(point2), 5);
		Assert.areEqual(point1.dotNormal(point2), -2);
		
		point1.set(1, 0);
		point2.set(4, 3);
		Assert.areEqual(point1.dot(point2), 4);
		Assert.areEqual(point1.dotNormal(point2), 3);
		
		point1.set(2, 4);
		point2.set(3, 5);
		Assert.areEqual(point1.dot(point2), 26);
		Assert.areEqual(point1.dotNormal(point2), 2 * 5 + 4 * -3);// -2
	}
	
	@Test
	function testDotUnit()
	{
		point1.set(0, 1);
		point2.set(0, 100);
		FlxAssert.areNear(point1.dotUnit(point2), 1);
		point1.normalize();
		point2.normalize();
		FlxAssert.areNear(point1.dotUnit(point2), 1);
		
		point1.set(0, 100);
		point2.set(1, 0);
		FlxAssert.areNear(point1.dotUnit(point2), 0);
		point1.normalize();
		point2.normalize();
		FlxAssert.areNear(point1.dotUnit(point2), 0);
		
		point1.set(1, 1);
		point2.set(1, 0);
		FlxAssert.areNear(point1.dotUnit(point2), Math.sqrt(1/2));
		point1.normalize();
		point2.normalize();
		FlxAssert.areNear(point1.dotUnit(point2), Math.sqrt(1/2));
	}
	
	@Test
	function testProjectTo()
	{
		point1.set(10, 4);
		point2.set(0, 5);
		assertPointEquals(point1.projectTo(point2), 0, 4);
		assertPointEquals(point1.projectToNormal(point2), 10, 0);
		point2.normalize();
		assertPointEquals(point1.projectToUnit(point2), 0, 4);
		
		point1.set(10, 4);
		point2.set(0, 50);
		assertPointEquals(point1.projectTo(point2), 0, 4);
		assertPointEquals(point1.projectToNormal(point2), 10, 0);
		point2.normalize();
		assertPointEquals(point1.projectToUnit(point2), 0, 4);
		
		point1.set(10, 4);
		point2.set(10, 0);
		assertPointEquals(point1.projectTo(point2), 10, 0);
		assertPointEquals(point1.projectToNormal(point2), 0, 4);
		point2.normalize();
		assertPointEquals(point1.projectToUnit(point2), 10, 0);
		
		point1.set(10, 0);
		point2.set(1000, 1000);
		assertPointNearlyEquals(point1.projectTo(point2), 5, 5);
		assertPointNearlyEquals(point1.projectToNormal(point2), 5, -5);
		point2.normalize();
		assertPointNearlyEquals(point1.projectToUnit(point2), 5, 5);
		
		// 30 60 90 triangle
		final sqrt3 = Math.sqrt(3);
		point1.set(-1, 1).add(sqrt3, sqrt3);
		point2.set(1000, 1000);
		assertPointEquals(point1.projectTo(point2), sqrt3, sqrt3);
		assertPointNearlyEquals(point1.projectToNormal(point2), -1, 1);
		point2.normalize();
		assertPointNearlyEquals(point1.projectToUnit(point2), sqrt3, sqrt3);
		
		point1.set(2, 5);
		point2.set(-5, 2);
		assertPointNearlyEquals(point1.projectTo(point2), 0, 0);
		assertPointNearlyEquals(point1.projectToNormal(point2), 2, 5);
		point2.normalize();
		assertPointNearlyEquals(point1.projectToUnit(point2), 0, 0);
	}
	
	@Test
	function testIsParallel()
	{
		function assertIsParallel(p1:FlxPoint, p2:FlxPoint, ?msg:String, ?pos)
		{
			Assert.isTrue(point1.isParallel(point2), msg != null ? msg : 'Expected $p1 to be parallel to $p2', pos);
		}
		
		function assertIsNotParallel(p1:FlxPoint, p2:FlxPoint, ?msg:String, ?pos)
		{
			Assert.isFalse(point1.isParallel(point2), msg != null ? msg : 'Expected $p1 to NOT be parallel to $p2', pos);
		}
		
		assertIsNotParallel(point1.set(2, 5), point2.set(-5, 2));
		
		assertIsParallel(point1.set(2, 5), point2.set(20, 50));
		
		assertIsParallel(point1.set(1, 1), point2.set(-1, -1));
		
		assertIsNotParallel(point1.set(100, 100), point2.set(100, 101));
		
		assertIsNotParallel(point1.set(100, 1000), point2.set(100, 1001));
	}
	
	@Test
	function testIsPerpendicular()
	{
		function assertIsPerpendicular(p1:FlxPoint, p2:FlxPoint, ?msg:String, ?pos)
		{
			Assert.isTrue(point1.isPerpendicular(point2), msg != null ? msg : 'Expected $p1 to be perpendicular to $p2', pos);
		}
		
		function assertIsNotPerpendicular(p1:FlxPoint, p2:FlxPoint, ?msg:String, ?pos)
		{
			Assert.isFalse(point1.isPerpendicular(point2), msg != null ? msg : 'Expected $p1 to NOT be perpendicular to $p2', pos);
		}
		
		assertIsPerpendicular(point1.set(2, 5), point2.set(-5, 2));
		assertIsPerpendicular(point1.set(2, 5), point2.set(5, -2));
		assertIsPerpendicular(point1.set(2, -5), point2.set(5, 2));
		assertIsPerpendicular(point1.set(-2, 5), point2.set(5, 2));
		
		assertIsNotPerpendicular(point1.set(2, 5), point2.set(20, 50));
		
		assertIsNotPerpendicular(point1.set(1, 1), point2.set(-1, -1));
		
		assertIsNotPerpendicular(point1.set(100, 100), point2.set(-100, 101));
		
		assertIsNotPerpendicular(point1.set(100, 1000), point2.set(-1001, 100));
	}
	
	@Test
	function testBounce()
	{
		point2.set(1, 0);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounce(point2, 1), -10, 20);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounce(point2, 0.5), -5, 20);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounce(point2, 0), 0, 20);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounceWithFriction(point2, 1, 1), -10, 20);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounceWithFriction(point2, 0.25, 0.5), -2.5, 10);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounceWithFriction(point2, 0, 0.25), 0, 5);
		
		point2.set(1, -1).normalize();
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounce(point2, 1), 20, 10);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounce(point2, 0.5), 17.5, 12.5);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounce(point2, 0), 15, 15);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounceWithFriction(point2, 1, 1), 20, 10);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounceWithFriction(point2, 1, 0.5), 12.5, 2.5);
		point1.set(10, 20);
		assertPointNearlyEquals(point1.bounceWithFriction(point2, 1, 0), 5, -5);
	}
	
	function assertPointEquals(p:FlxPoint, x:Float, y:Float, ?msg:String, ?info:PosInfos)
	{
		FlxAssert.pointsEqualXY(x, y, p, msg, info);
	}

	function assertPointNearlyEquals(p:FlxPoint, x:Float, y:Float, tolerance:Float = .01, ?msg:String, ?info:PosInfos)
	{
		FlxAssert.pointNearXY(x, y, p, tolerance, msg, info);
	}
}
